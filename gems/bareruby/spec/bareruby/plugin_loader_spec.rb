# frozen_string_literal: true

require "bareruby/plugin_loader"

RSpec.describe BareRuby::PluginLoader do
  describe "#available?" do
    subject { described_class.new(:machine).available?(value) }

    before { allow(Gem).to receive(:loaded_specs).and_return(gemspecs) }

    context "with the host" do
      let(:value) { "host" }
      let(:gemspecs) { {} }

      it { is_expected.to be(true) }
    end

    context "with a gem in the bundle" do
      let(:value) { "example-board" }
      let(:gem_name) { "bareruby-machine-example-board" }
      let(:gemspecs) { { gem_name => Gem::Specification.new(gem_name, "0.1.0") } }

      it { is_expected.to be(true) }
    end

    context "with a gem that is not in the bundle" do
      let(:value) { "example-board" }
      let(:gemspecs) { {} }

      it { is_expected.to be(false) }
    end
  end

  describe "#root" do
    subject { described_class.new(kind).root(value) }

    context "with the host binding" do
      let(:kind) { :binding }
      let(:value) { "host" }

      it { is_expected.to eq(File.expand_path("../../binding/host", __dir__)) }
    end

    context "with a binding gem in the bundle" do
      let(:kind) { :binding }
      let(:value) { "example-first_sdk" }
      let(:gem_name) { "bareruby-binding-example-first_sdk" }
      let(:gemspec) { Gem::Specification.new(gem_name, "0.1.0") }

      before do
        allow(Gem).to receive(:loaded_specs).and_return(gem_name => gemspec)
        allow(gemspec).to receive(:gem_dir).and_return("/gems/bareruby-binding-example-first_sdk-0.1.0")
      end

      it { is_expected.to eq("/gems/bareruby-binding-example-first_sdk-0.1.0") }
    end
  end

  describe "#load" do
    subject(:plugin) { described_class.new(kind).load(value) }

    context "with the host machine" do
      let(:kind) { :machine }
      let(:value) { "host" }

      it { is_expected.to be_an_instance_of(BareRuby::Machine::Host) }
    end

    context "with the host binding" do
      let(:kind) { :binding }
      let(:value) { "host" }

      it { is_expected.to be_an_instance_of(BareRuby::Binding::Host) }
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

      context "when the gem does not define the class in its metadata" do
        let(:value) { "missing_class" }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-missing_class does not define BareRuby::Machine::MissingClass::Plugin
        TEXT

        it { expect { plugin }.to raise_error(BareRuby::Error, expected_text) }
      end

      context "when the gem does not have the file named after the gem" do
        let(:value) { "missing_file" }
        let(:metadata) { { "bareruby_machine" => "BareRuby::Machine::MissingFile::Plugin" } }
        let(:gemspec) { Gem::Specification.new(gem_name, "0.1.0") { |spec| spec.metadata = metadata } }

        let(:expected_text) { <<~TEXT.chomp }
          the gem bareruby-machine-missing_file cannot be loaded: cannot load such file -- bareruby/machine/missing_file
        TEXT

        it { expect { plugin }.to raise_error(BareRuby::Error, expected_text) }
      end
    end
  end
end
