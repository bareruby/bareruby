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
    end
  end
end
