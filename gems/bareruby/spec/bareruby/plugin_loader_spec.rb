# frozen_string_literal: true

require "bareruby/plugin_loader"

RSpec.describe BareRuby::PluginLoader do
  describe "#load" do
    subject(:plugin) { described_class.new(kind).load(value) }

    context "with the host machine" do
      let(:kind) { :machine }
      let(:value) { "host" }

      it { is_expected.to be_an_instance_of(BareRuby::Machine::Host) }
    end

    context "with a machine gem in the bundle" do
      let(:kind) { :machine }
      let(:gem_name) { "bareruby-machine-#{value}" }
      let(:gem_directory) { File.expand_path("../fixtures/gems/#{gem_name}", __dir__) }
      let(:gemspec) { Gem::Specification.load(File.join(gem_directory, "#{gem_name}.gemspec")) }

      before do
        allow(Gem).to receive(:loaded_specs).and_return(gem_name => gemspec)
        $LOAD_PATH.unshift(File.join(gem_directory, "lib"))
      end

      after { $LOAD_PATH.shift }

      context "when the gem defines the class in its metadata" do
        let(:value) { "example-board" }

        it { is_expected.to be_an_instance_of(BareRuby::Machine::Example::Board::Plugin) }
      end
    end
  end
end
