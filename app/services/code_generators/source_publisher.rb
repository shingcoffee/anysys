# frozen_string_literal: true

module CodeGenerators
  # Publishes generator source edits into the running process. Edits need a
  # reloading-enabled autoloader: with reloading off (production) the process
  # would keep the old class while the next boot loads the new file, so the
  # edit is refused before disk changes. A source that fails to load is rolled
  # back to the previous file so the last good generator survives.
  class SourcePublisher
    include Loggable

    Result = Data.define(:errors) do
      def success? = errors.empty?
    end

    def self.write(path, source) = new(path).call(source)
    def self.delete(path) = new(path).call(nil)

    def initialize(path)
      @path = Pathname(path)
    end

    def call(source)
      unless loader.reloading_enabled?
        return Result.new(errors: [I18n.t("maint_platform.flash.code_generators.reloading_disabled")])
      end

      previous = @path.file? ? @path.read : nil
      begin
        replace(source)
        load!
      rescue StandardError, ScriptError => e
        replace(previous)
        restore_loaded_state
        return Result.new(errors: [I18n.t("maint_platform.flash.code_generators.load_failed", error: e.message)])
      end
      Result.new(errors: [])
    end

    private

    def loader = Rails.autoloaders.main

    def replace(source)
      if source.nil?
        File.delete(@path) if @path.file?
      else
        FileUtils.mkdir_p(@path.dirname)
        File.atomic_write(@path.to_s) { |file| file.write(source) }
      end
    end

    def load!
      loader.reload
      GeneratorRegistry.instance.reload!
    end

    def restore_loaded_state
      load!
    rescue StandardError, ScriptError => e
      log_error "Generator registry did not reload after restoring #{@path}: #{e.class}: #{e.message}"
    end
  end
end
