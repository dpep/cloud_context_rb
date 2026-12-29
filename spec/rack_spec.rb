describe CloudContext::Rack do
  describe '.from_env' do
    let(:env) { { "HTTP_#{CloudContext.http_header}" => header_value } }
    let(:events) { [] }

    around do |example|
      callback = ->(*, payload) { events << payload }

      ActiveSupport::Notifications.subscribed(callback, 'malformed.cloud_context') do
        example.run
      end
    end

    context 'with a valid header' do
      let(:header_value) { '{"abc":123}' }

      it 'updates the context silently' do
        expect { described_class.from_env(env) }.not_to output.to_stderr

        expect(CloudContext.to_h).to eq({ 'abc' => 123 })
        expect(events).to be_empty
      end
    end

    context 'with a malformed header' do
      let(:header_value) { '{oops' }

      it 'emits a notification instead of raising' do
        described_class.from_env(env)

        expect(CloudContext).to be_empty
        expect(events).to contain_exactly(
          { error: an_instance_of(JSON::ParserError), value: header_value }
        )
      end

      it 'warns when ActiveSupport::Notifications is not loaded' do
        hide_const('ActiveSupport::Notifications')

        expect { described_class.from_env(env) }.to output(
          /ignoring invalid #{CloudContext.http_header} header/
        ).to_stderr
        expect(CloudContext).to be_empty
      end
    end
  end

  describe '#call' do
    subject do
      header CloudContext.http_header, JSON.generate(CloudContext.to_h)

      # use rack-test to normalize headers
      headers = current_session.instance_variable_get(:@env)
      env = Rack::MockRequest.env_for('/', headers)

      CloudContext::Rack::Adapter.new(app).call(env)
    end

    let(:app) { ->(*) {} }

    it 'yields to the app' do
      expect(app).to receive(:call)
      subject
    end

    it 'returns a proper rack response' do
      expect(app).to receive(:call) do
        [200, {'content-type' => 'text/plain'}, ['OK']]
      end

      env = Rack::MockRequest.env_for('/')
      Rack::Lint.new(CloudContext::Rack::Adapter.new(app)).call(env)
    end

    it 'propogates this context into Rack' do
      CloudContext['abc'] = 123
      CloudContext['foo'] = 'bar'

      expect(app).to receive(:call) do
        expect(CloudContext['abc']).to eq 123
        expect(CloudContext['foo']).to eq 'bar'
      end

      subject
    end

    it 'isolates this context from Rack' do
      CloudContext['abc'] = 123

      expect(app).to receive(:call) do
        CloudContext.delete('abc')
        CloudContext['xyz'] = '999'
      end

      subject

      expect(CloudContext.to_h).to eq({ 'abc' => 123 })
    end

    it 'isolates Rack from this context' do
      CloudContext['abc'] = 123

      expect(app).to receive(:call) do
        expect(CloudContext).to be_empty
      end

      CloudContext::Rack::Adapter.new(app).call({})
    end
  end

  context 'as Rack middleware' do
    subject do
      header CloudContext.http_header, JSON.generate(CloudContext.to_h)
      JSON::load(get('/').body)
    end

    let(:app) do
      Rack::Builder.new do
        use Rack::Lint
        use CloudContext::Rack::Adapter

        run (lambda do |env|
          context = JSON.generate(CloudContext.to_h)
          [200, {'content-type' => 'application/json'}, [context]]
        end)
      end
    end

    it 'returns the context' do
      is_expected.to be_a Hash
      is_expected.to be_empty
    end

    it 'parses the headers correctly' do
      CloudContext['abc'] = '123'
      CloudContext['foo'] = 'bar'

      is_expected.to eq({ 'abc' => '123', 'foo' => 'bar' })
    end

    it 'resets between requests' do
      CloudContext['abc'] = '123'
      is_expected.to eq({ 'abc' => '123' })

      with_session('without header') do
        expect(JSON::load(get('/').body)).to be_empty
      end
    end
  end
end
