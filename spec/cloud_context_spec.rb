describe CloudContext do
  describe '.[]' do
    it 'gets values' do
      CloudContext['abc'] = 123
      expect(CloudContext['abc']).to eq 123
    end

    it 'stringifies keys' do
      CloudContext[:abc] = 123
      expect(CloudContext[:abc]).to eq 123
      expect(CloudContext['abc']).to eq 123

      CloudContext[123] = 456
      expect(CloudContext[123]).to eq 456
      expect(CloudContext['123']).to eq 456
    end
  end

  describe '.[]=' do
    it 'deletes keys set to nil' do
      CloudContext['abc'] = 123
      expect(CloudContext['abc']).to eq 123

      CloudContext['abc'] = nil
      expect(CloudContext).to be_empty
    end

    it 'returns the assigned value' do
      expect(CloudContext['abc'] = 123).to eq 123
      expect(CloudContext['abc'] = nil).to eq nil
    end

    it 'ensures key can be serialized' do
      expect { CloudContext["\xff"] = 123 }.to raise_error(JSON::GeneratorError)
      expect(CloudContext).to be_empty
    end

    it 'ensures value can be serialized and deserialized' do
      expect {
        CloudContext['abc'] = :abc
      }.to raise_error(ArgumentError)

      expect {
        CloudContext['abc'] = Time.now
      }.to raise_error(ArgumentError)
    end
  end

  describe '.delete' do
    it 'removes a key' do
      CloudContext['abc'] = 123
      expect(CloudContext['abc']).to eq 123

      CloudContext.delete('abc')
      expect(CloudContext).to be_empty
    end
  end

  describe '.each' do
    it 'yields each key/value pair' do
      CloudContext['a'] = 1
      CloudContext['b'] = 2

      pairs = []
      CloudContext.each { |k, v| pairs << [k, v] }

      expect(pairs).to contain_exactly(['a', 1], ['b', 2])
    end

    it 'returns an Enumerator without a block' do
      CloudContext['a'] = 1

      expect(CloudContext.each).to be_an(Enumerator)
      expect(CloudContext.each.to_a).to eq([['a', 1]])
    end
  end

  describe '.keys' do
    it 'returns the keys' do
      CloudContext['a'] = 1
      CloudContext[:b] = 2

      expect(CloudContext.keys).to contain_exactly('a', 'b')
    end

    it 'is empty when no context is set' do
      expect(CloudContext.keys).to eq([])
    end
  end

  describe '.values' do
    it 'returns the values' do
      CloudContext['a'] = 1
      CloudContext['b'] = 'two'

      expect(CloudContext.values).to contain_exactly(1, 'two')
    end

    it 'is empty when no context is set' do
      expect(CloudContext.values).to eq([])
    end
  end

  describe '.http_header' do
    subject { described_class.http_header }

    it 'has a default value' do
      is_expected.to be_a String
      is_expected.not_to be_empty
    end

    it 'can be updated' do
      described_class.http_header = 'CC_'
      is_expected.to eq 'CC_'
    end
  end

  describe '.empty?' do
    it { is_expected.to be_empty }

    it 'works for counter examples' do
      CloudContext['abc'] = 123

      is_expected.not_to be_empty
    end
  end

  describe '.fetch' do
    before { CloudContext['abc'] = 123 }

    it 'gets values' do
      expect(CloudContext.fetch('abc')).to eq 123
    end

    it 'normalizes keys' do
      expect(CloudContext.fetch(:abc)).to eq 123
    end

    it 'raises when key missing' do
      expect {
        CloudContext.fetch('xyz')
      }.to raise_error(KeyError)
    end
  end

  describe '.clear' do
    before { CloudContext['abc'] = 123 }

    it 'clears all values' do
      CloudContext.clear
      is_expected.to be_empty
    end
  end

  describe '.update' do
    it 'updates the context' do
      CloudContext.update('abc' => 123)
      expect(CloudContext['abc']).to eq 123
    end

    it 'normalizes the keys' do
      CloudContext.update(abc: 123)
      expect(CloudContext.to_h).to eq({ 'abc' => 123 })
    end

    it 'accepts many inputs, like Hash#update' do
      CloudContext.update({ abc: 123 }, { foo: 'bar' })
      expect(CloudContext['abc']).to eq 123
      expect(CloudContext['foo']).to eq 'bar'
    end

    it 'returns self, like Hash#update' do
      expect(CloudContext.update(abc: 123)).to be CloudContext
    end
  end

  describe '.contextualize' do
    it 'isolates two contexts' do
      CloudContext['abc'] = 123
      expect(CloudContext.to_h).to eq({ 'abc' => 123 })

      CloudContext.contextualize do
        expect(CloudContext).to be_empty
        CloudContext['foo'] = 'bar'
        expect(CloudContext.to_h).to eq({ 'foo' => 'bar' })
      end

      expect(CloudContext.to_h).to eq({ 'abc' => 123 })
    end

    it 'ensures against exceptions' do
      CloudContext['abc'] = 123

      expect {
        CloudContext.contextualize do
          CloudContext['foo'] = 'bar'
          raise IOError, 'oh no!'
        end
      }.to raise_error(IOError)

      expect(CloudContext.to_h).to eq({ 'abc' => 123 })
    end
  end

  describe '.with' do
    before { CloudContext.update(request_id: 'abc', locale: 'en') }

    it 'inherits the parent context and scopes overrides and writes to the block' do
      result = CloudContext.with(locale: 'fr') do
        expect(CloudContext.to_h).to eq({ 'request_id' => 'abc', 'locale' => 'fr' })
        CloudContext[:user_id] = 7
        :done
      end

      expect(result).to eq :done
      expect(CloudContext.to_h).to eq({ 'request_id' => 'abc', 'locale' => 'en' })
    end

    it 'restores the enclosing override after a nested deletion' do
      CloudContext.with(locale: 'fr') do
        CloudContext.with('locale' => nil) do
          expect(CloudContext.to_h).to eq({ 'request_id' => 'abc' })
        end
        expect(CloudContext[:locale]).to eq 'fr'
      end
    end

    it 'restores the parent when the block raises' do
      expect {
        CloudContext.with(locale: 'fr') { raise IOError, 'oh no!' }
      }.to raise_error(IOError)

      expect(CloudContext[:locale]).to eq 'en'
    end

    it 'restores the parent when an override fails validation' do
      expect {
        CloudContext.with(locale: 'fr', invalid: Time.now) { fail 'unexpected yield' }
      }.to raise_error(ArgumentError)

      expect(CloudContext[:locale]).to eq 'en'
    end
  end

  describe '.size' do
    it { expect(described_class.size).to eq 0 }

    it 'tracks each key added' do
      CloudContext['a'] = 1
      expect(described_class.size).to eq 1
      CloudContext['b'] = 2
      expect(described_class.size).to eq 2
      CloudContext['c'] = 3
      expect(described_class.size).to eq 3
    end

    it 'tracks keys deleted' do
      CloudContext['a'] = 1
      expect(described_class.size).to eq 1

      CloudContext.delete('a')
      expect(described_class.size).to eq 0
    end
  end

  describe '.bytesize' do
    subject { described_class.bytesize }

    it { is_expected.to eq 0 }

    it 'increases with key and value size' do
      CloudContext['a'] = 1

      is_expected.to eq 7
    end

    it 'is bigger with bigger keys' do
      CloudContext['abc'] = 1

      is_expected.to eq 9
    end

    it 'is bigger with string values' do
      CloudContext['abc'] = '1'

      is_expected.to eq 11
    end

    it 'is bigger with bigger values' do
      CloudContext['abc'] = '123'

      is_expected.to eq 13
    end
  end

  describe '.update_from_json' do
    subject(:update) { CloudContext.update_from_json(value) }

    context 'with valid context' do
      let(:value) { '{"abc":123}' }

      it 'updates the context silently' do
        expect { update }.not_to emit_notification('malformed.cloud_context')
        expect(CloudContext.to_h).to eq({ 'abc' => 123 })
      end
    end

    {
      'unparseable JSON' => '{oops',
      'an invalid UTF-8 key' => %({"\xff":123}),
      'an invalid UTF-8 value' => %({"bad":"\xff"}),
      'an infinite number' => '{"bad":1e999}',
    }.each do |description, malformed|
      context "with #{description}" do
        let(:value) { malformed }

        it 'emits a notification and leaves the context alone' do
          expect { update }.to emit_notification('malformed.cloud_context').with(
            error: JSON::JSONError,
            value:,
          ).once

          expect(CloudContext).to be_empty
        end
      end
    end

    {
      'null' => 'null',
      'a number' => '123',
      'an array' => '[["abc",123]]',
      'something other than a string' => { 'abc' => 123 },
    }.each do |description, malformed|
      context "with #{description}" do
        let(:value) { malformed }

        it 'emits a notification and leaves the context alone' do
          expect { update }.to emit_notification('malformed.cloud_context').with(error: TypeError, value:).once
          expect(CloudContext).to be_empty
        end
      end
    end

    context 'when only part of it is malformed' do
      let(:value) { %({"abc":123,"bad":"\xff"}) }

      it 'keeps the keys before that part' do
        expect { update }.to emit_notification('malformed.cloud_context').once
        expect(CloudContext.to_h).to eq({ 'abc' => 123 })
      end
    end

    context 'when ActiveSupport::Notifications is not loaded' do
      let(:value) { '{oops' }

      before { hide_const('ActiveSupport::Notifications') }

      it 'warns without leaking the value' do
        expect { update }.to output(/malformed context: JSON::ParserError$/).to_stderr
        expect(CloudContext).to be_empty
      end
    end
  end

  describe 'threading' do
    before { CloudContext['abc'] = 123 }

    it 'isolates each threads context' do
      res = Fiber.new do
        CloudContext['abc']
      end.resume

      expect(res).to be nil
    end

    it 'isolates context from threads' do
      Fiber.new do
        CloudContext['abc'] = 456
      end.resume

      expect(CloudContext['abc']).to eq 123
    end
  end
end
