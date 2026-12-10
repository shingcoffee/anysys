# frozen_string_literal: true

require "rails_helper"

RSpec.describe Captcha::RequestSnapshot do
  let(:session) { {} }

  def post_request(params:, ip: "1.2.3.4", path: "/auth/sign_in", browser_session: session)
    env = Rack::MockRequest.env_for(path, method: "POST", params: params)
    env["REMOTE_ADDR"] = ip
    env["rack.session"] = browser_session
    ActionDispatch::Request.new(env)
  end

  it "round-trips a captured POST for the same IP and path" do
    capture = described_class.capture(post_request(params: { "user" => { "email" => "a@b.c" } }))
    payload = described_class.take!(capture.token, request: post_request(params: {}), path: "/auth/sign_in")

    expect(payload["path"]).to eq("/auth/sign_in")
    expect(payload.dig("params", "user", "email")).to eq("a@b.c")
    expect(payload["binding"]).to eq(Digest::SHA256.hexdigest(session.fetch(Captcha::SessionBinding::KEY)))
    expect(described_class.take!(capture.token, request: post_request(params: {}), path: "/auth/sign_in")).to be_nil
  end

  it "does not consume a snapshot for a different IP" do
    capture = described_class.capture(post_request(params: { "n" => "1" }))
    expect(described_class.take!(capture.token, request: post_request(params: {}, ip: "9.9.9.9"))).to be_nil
    expect(described_class.take!(capture.token, request: post_request(params: {}))).to be_present
  end

  it "does not consume a snapshot when the return path does not match" do
    capture = described_class.capture(post_request(params: { "n" => "1" }, path: "/auth/sign_in"))
    expect(described_class.take!(capture.token, request: post_request(params: {}), path: "/auth/sign_up")).to be_nil
    expect(described_class.take!(capture.token, request: post_request(params: {}), path: "/auth/sign_in")).to be_present
  end

  it "rejects the same-IP snapshot cookie in another session without consuming the original" do
    capture = described_class.capture(post_request(params: { "n" => "1" }))
    other = post_request(params: {}, browser_session: {})
    Captcha::SessionBinding.digest(other.session, create: true)
    expect(described_class.take!(capture.token, request: other)).to be_nil
    expect(described_class.take!(capture.token, request: post_request(params: {}))).to be_present
  end

  it "binds the full query and host, not just the path" do
    capture = described_class.capture(post_request(params: {}, path: "/auth/sign_in?locale=en"))
    request = post_request(params: {})
    expect(described_class.take!(capture.token, request: request, query: "locale=zh-CN")).to be_nil
    request.set_header("HTTP_HOST", "other.example.test")
    expect(described_class.take!(capture.token, request: request, query: "locale=en")).to be_nil
    expect(described_class.take!(capture.token, request: post_request(params: {}), query: "locale=en")).to be_present
  end

  it "does not persist uploads or metadata before Rails verifies the original request" do
    request = post_request(params: {})
    allow(Captcha::OriginalRequestVerifier).to receive(:verify!).with(request).and_raise(ActionController::InvalidAuthenticityToken)
    expect(ActiveStorage::Blob).not_to receive(:create_and_upload!)
    expect(described_class.cache).not_to receive(:write)
    expect { described_class.capture(request) }.to raise_error(ActionController::InvalidAuthenticityToken)
  end

  def upload(content = "x", name: "x.txt")
    Rack::Multipart::UploadedFile.new(io: StringIO.new(content), filename: name, content_type: "text/plain")
  end

  def multipart_request(fields)
    boundary = "SnapshotSpec"
    body = fields.map do |name, value, filename|
      disposition = filename ? %(name="#{name}"; filename="#{filename}"\r\nContent-Type: text/plain) : %(name="#{name}")
      "--#{boundary}\r\nContent-Disposition: form-data; #{disposition}\r\n\r\n#{value}\r\n"
    end.join + "--#{boundary}--\r\n"
    env = Rack::MockRequest.env_for("/auth/sign_in", method: "POST", input: body,
                                    "CONTENT_TYPE" => "multipart/form-data; boundary=#{boundary}")
    env["REMOTE_ADDR"] = "1.2.3.4"
    env["rack.session"] = session
    ActionDispatch::Request.new(env)
  end

  it "extracts uploads at any nesting depth under their full field names" do
    capture = described_class.capture(multipart_request([
      ["entity[name]", "Ann"],
      ["entity[bypass]", "x", "x.txt"],
      ["entity[docs][]", "a", "a.txt"],
      ["entity[docs][]", "b", "b.txt"],
      ["top", "x", "x.txt"]
    ]))
    payload = described_class.take!(capture.token, request: post_request(params: {}))

    expect(payload["params"]).to eq("entity" => { "name" => "Ann" })
    expect(payload["files"].keys).to contain_exactly("entity[bypass]", "entity[docs][]", "top")
    expect(payload["files"]["entity[docs][]"].pluck("filename")).to eq(%w[a.txt b.txt])
    expect(Marshal.load(Marshal.dump(payload))).to eq(payload)
  end

  it "rejects a nested upload over the per-file limit and purges what it stored" do
    stub_const("Captcha::ThrottlePresets::MAX_FILE_BYTES", 2)
    expect do
      capture = described_class.capture(post_request(params: { "entity" => { "a" => upload("x"), "b" => upload("xyz") } }))
      expect(capture).to have_attributes(token: nil, oversize: true)
    end.not_to change(ActiveStorage::Blob, :count)
  end

  it "refuses new uploads once pending snapshot storage reaches the budget" do
    stub_const("Captcha::ThrottlePresets::MAX_PENDING_SNAPSHOT_BYTES", 3)
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("abc"), filename: "p.txt",
                                           key: "#{described_class::BLOB_KEY_PREFIX}#{SecureRandom.uuid}")
    expect do
      capture = described_class.capture(post_request(params: { "f" => upload }))
      expect(capture.oversize).to be(true)
    end.not_to change(ActiveStorage::Blob, :count)
  end

  it "purges unattached snapshot blobs older than the TTL" do
    blob = ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("x"),
      filename: "x.txt",
      content_type: "text/plain",
      key: "#{described_class::BLOB_KEY_PREFIX}#{SecureRandom.uuid}"
    )
    blob.update_columns(created_at: 20.minutes.ago)

    described_class.prune_orphans!(older_than: 10.minutes.ago)

    expect(ActiveStorage::Blob.where(id: blob.id)).not_to exist
  end
end
