# frozen_string_literal: true

require "rails_helper"

RSpec.describe CodeGenerators::SourcePublisher do
  let(:dir) { Pathname(Dir.mktmpdir("source_publisher")) }
  let(:path) { dir.join("demo/demo_generator.rb") }
  let(:loader) { Rails.autoloaders.main }
  let(:registry) { CodeGenerators::GeneratorRegistry.instance }

  before do
    allow(loader).to receive(:reloading_enabled?).and_return(true)
    allow(loader).to receive(:reload)
    allow(registry).to receive(:reload!)
  end

  after { FileUtils.rm_rf(dir) }

  def seed(source)
    FileUtils.mkdir_p(path.dirname)
    File.write(path, source)
  end

  describe ".write" do
    it "refuses before touching disk when code reloading is disabled" do
      allow(loader).to receive(:reloading_enabled?).and_return(false)
      seed("old")

      result = described_class.write(path, "new")

      expect(result).not_to be_success
      expect(result.errors).to eq([I18n.t("maint_platform.flash.code_generators.reloading_disabled")])
      expect(File.read(path)).to eq("old")
      expect(loader).not_to have_received(:reload)
    end

    it "publishes the new source and reloads the loader and registry" do
      seed("old")

      result = described_class.write(path, "new")

      expect(result).to be_success
      expect(File.read(path)).to eq("new")
      expect(loader).to have_received(:reload).once
      expect(registry).to have_received(:reload!).once
    end

    it "restores the previous source and reloads it when the new source fails to load" do
      seed("old")
      calls = 0
      allow(registry).to receive(:reload!) { raise NameError, "uninitialized constant Broken" if (calls += 1) == 1 }

      result = described_class.write(path, "new")

      expect(result).not_to be_success
      expect(result.errors).to eq([
        I18n.t("maint_platform.flash.code_generators.load_failed", error: "uninitialized constant Broken")
      ])
      expect(File.read(path)).to eq("old")
      expect(registry).to have_received(:reload!).twice
    end

    it "removes a newly created file when it fails to load" do
      calls = 0
      allow(loader).to receive(:reload) { raise "boom in class body" if (calls += 1) == 1 }

      result = described_class.write(path, "new")

      expect(result).not_to be_success
      expect(File.exist?(path)).to be(false)
    end
  end

  describe ".delete" do
    it "refuses before deleting when code reloading is disabled" do
      allow(loader).to receive(:reloading_enabled?).and_return(false)
      seed("old")

      expect(described_class.delete(path)).not_to be_success
      expect(File.read(path)).to eq("old")
    end

    it "deletes the source and reloads" do
      seed("old")

      expect(described_class.delete(path)).to be_success
      expect(File.exist?(path)).to be(false)
      expect(registry).to have_received(:reload!).once
    end

    it "restores the source when the registry fails to reload without it" do
      seed("old")
      calls = 0
      allow(registry).to receive(:reload!) { raise LoadError, "still referenced" if (calls += 1) == 1 }

      expect(described_class.delete(path)).not_to be_success
      expect(File.read(path)).to eq("old")
    end
  end
end
