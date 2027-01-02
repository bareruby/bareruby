# frozen_string_literal: true

require "bareruby/adapter_loader"

RSpec.describe BareRuby::AdapterLoader do
  describe "#load" do
    subject(:adapter) { described_class.new.load(target) }

    context "with a target of the host machine" do
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }

      it { is_expected.to be_an_instance_of(BareRuby::Machine::HostAdapter) }
      it { expect(adapter.machine).to be_an_instance_of(BareRuby::Machine::Host) }
      it { expect(adapter.binding).to be_an_instance_of(BareRuby::Binding::Host) }
    end

    context "with a target of a machine gem" do
      let(:gems_directory) { File.expand_path("../fixtures/gems", __dir__) }
      let(:gem_directories) { gem_names.map { |name| File.join(gems_directory, name) } }
      let(:gemspec_paths) { gem_names.map { |name| File.join(gems_directory, name, "#{name}.gemspec") } }
      let(:gemspecs) { gemspec_paths.map { |path| Gem::Specification.load(path) } }

      before do
        allow(Gem).to receive(:loaded_specs).and_return(gemspecs.to_h { |gemspec| [gemspec.name, gemspec] })
        $LOAD_PATH.unshift(*gem_directories.map { |directory| File.join(directory, "lib") })
      end

      after { $LOAD_PATH.shift(gem_directories.size) }

      context "when the machine gem and the binding gem are in the bundle" do
        let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk] }
        let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-first_sdk" } }

        it { is_expected.to be_an_instance_of(BareRuby::Machine::Example::Board::FirstSDKAdapter) }
        it { expect(adapter.machine).to be_an_instance_of(BareRuby::Machine::Example::Board::Plugin) }
        it { expect(adapter.binding).to be_an_instance_of(BareRuby::Binding::Example::FirstSDK::Plugin) }
      end

      context "when the machine gem is not in the bundle" do
        let(:gem_names) { ["bareruby-binding-example-first_sdk"] }
        let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-first_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-example-board is not in the bundle.
          The target board needs it for the machine example-board.
          Add this line to Gemfile, then run `bundle install`:

            gem "bareruby-machine-example-board"
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the binding gem is not in the bundle and the machine gem requires a version of it" do
        let(:gem_names) { ["bareruby-machine-example-board"] }
        let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-first_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-binding-example-first_sdk is not in the bundle.
          The target board needs it for the binding example-first_sdk.
          Add this line to Gemfile, then run `bundle install`:

            gem "bareruby-binding-example-first_sdk", "~> 0.1"
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the binding gem is not in the bundle and the machine gem accepts every version of it" do
        let(:gem_names) { ["bareruby-machine-example-board"] }
        let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-second_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-binding-example-second_sdk is not in the bundle.
          The target board needs it for the binding example-second_sdk.
          Add this line to Gemfile, then run `bundle install`:

            gem "bareruby-binding-example-second_sdk"
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the machine does not support the binding" do
        let(:gem_names) { ["bareruby-machine-example-board"] }
        let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-third_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the machine example-board of the target board does not support the binding example-third_sdk.
          Bindings that the machine supports: example-first_sdk, example-second_sdk
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the target does not have a name and the machine gem is not in the bundle" do
        let(:gem_names) { [] }
        let(:target) { { "name" => nil, "machine" => "example-board", "binding" => nil } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-example-board is not in the bundle.
          The target needs it for the machine example-board.
          Add this line to Gemfile, then run `bundle install`:

            gem "bareruby-machine-example-board"
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the target does not have a name and the machine does not support the binding" do
        let(:gem_names) { ["bareruby-machine-example-board"] }
        let(:target) { { "name" => nil, "machine" => "example-board", "binding" => "example-third_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the machine example-board of the target does not support the binding example-third_sdk.
          Bindings that the machine supports: example-first_sdk, example-second_sdk
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the version of the binding gem is outside the requirement of the machine gem" do
        let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk] }
        let(:metadata) { { "bareruby_binding" => "BareRuby::Binding::Example::FirstSDK::Plugin" } }
        let(:binding_gemspec) { Gem::Specification.new(gem_names.last, "1.0.0") { |spec| spec.metadata = metadata } }
        let(:gemspecs) { [Gem::Specification.load(gemspec_paths.first), binding_gemspec] }
        let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-first_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-example-board requires bareruby-binding-example-first_sdk ~> 0.1.
          The version of bareruby-binding-example-first_sdk in the bundle is 1.0.0.
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the machine gem does not have the file of the adapter" do
        let(:gem_names) { %w[bareruby-machine-missing_adapter_file bareruby-binding-example-first_sdk] }
        let(:target) { { "name" => "board", "machine" => "missing_adapter_file", "binding" => "example-first_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-missing_adapter_file cannot load bareruby/machine/missing_adapter_file/first_sdk_adapter:
          cannot load such file -- bareruby/machine/missing_adapter_file/first_sdk_adapter
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the machine gem does not define the class of the adapter" do
        let(:gem_names) { %w[bareruby-machine-missing_adapter_class bareruby-binding-example-first_sdk] }
        let(:target) { { "name" => "board", "machine" => "missing_adapter_class", "binding" => "example-first_sdk" } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-missing_adapter_class does not define BareRuby::Machine::MissingAdapterClass::FirstSDKAdapter
        TEXT

        it { expect { adapter }.to raise_error(BareRuby::Error, expected_text) }
      end
    end
  end
end
