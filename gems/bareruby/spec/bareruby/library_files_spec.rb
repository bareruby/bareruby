# frozen_string_literal: true

require "bareruby/library_files"

RSpec.describe BareRuby::LibraryFiles do
  let(:gems_directory) { File.expand_path("../fixtures/gems", __dir__) }
  let(:binding_directory) { File.join(gems_directory, "bareruby-binding-example-first_sdk") }
  let(:machine_directory) { File.join(gems_directory, "bareruby-machine-example-board") }
  let(:gemspec_paths) { gem_names.map { |name| File.join(gems_directory, name, "#{name}.gemspec") } }
  let(:gemspecs) { gemspec_paths.map { |path| Gem::Specification.load(path) } }

  before do
    allow(Gem).to receive(:loaded_specs).and_return(gemspecs.to_h { |gemspec| [gemspec.name, gemspec] })
    # A gemspec that is loaded without Bundler answers the directory where RubyGems would install the gem.
    gemspecs.each { |gemspec| allow(gemspec).to receive(:gem_dir).and_return(File.join(gems_directory, gemspec.name)) }
  end

  describe "#libraries" do
    subject(:libraries) { described_class.new(target).libraries }

    let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-first_sdk" } }

    before { $LOAD_PATH.unshift(*gem_names.map { |name| File.join(gems_directory, name, "lib") }) }

    after { $LOAD_PATH.shift(gem_names.size) }

    context "with a target of the host and a library gem for the onboard LED" do
      let(:gem_names) { ["example-leds"] }
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }

      let(:library_path) { File.join(gems_directory, "example-leds/library/onboard_led.rb") }
      let(:binding_path) { File.expand_path("../../binding/host/library/onboard_led.rb", __dir__) }
      let(:native_path) { File.expand_path("../../binding/host/library/onboard_led.cpp", __dir__) }

      it { expect(libraries["onboard_led"]).to match([library_path, binding_path]) }
      it { expect(File).to exist(native_path) }
    end

    context "with a library gem in the bundle" do
      let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk example-devices] }

      let(:library_path) { File.join(gems_directory, "example-devices/library/switch.rb") }
      let(:library_only_path) { File.join(gems_directory, "example-devices/library/example/thermometer.rb") }
      let(:binding_path) { File.join(binding_directory, "library/switch.rb") }
      let(:machine_path) { File.join(machine_directory, "library/switch.rb") }

      it { expect(libraries.keys).to contain_exactly("switch", "example/thermometer") }
      it { expect(libraries["switch"]).to match([library_path, binding_path, machine_path]) }
      it { expect(libraries["example/thermometer"]).to match([library_only_path]) }
    end

    context "when several library gems have a file of the same name" do
      let(:gem_names) { %w[example-panels example-buttons example-devices] }
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }

      let(:devices_path) { File.join(gems_directory, "example-devices/library/switch.rb") }
      let(:buttons_path) { File.join(gems_directory, "example-buttons/library/switch.rb") }
      let(:panels_path) { File.join(gems_directory, "example-panels/library/switch.rb") }

      it { expect(libraries["switch"]).to match([devices_path, buttons_path, panels_path]) }
    end

    context "when a library gem does not have the file named after the gem" do
      let(:gem_names) { [] }
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }
      let(:metadata) { { "bareruby_library" => "Example::MissingFile::Plugin" } }
      let(:gemspecs) { [Gem::Specification.new("example-missing_file", "0.1.0") { |spec| spec.metadata = metadata }] }

      let(:expected_text) { <<~TEXT.chomp }
        the gem example-missing_file cannot be loaded: cannot load such file -- example/missing_file
      TEXT

      it { expect { libraries }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "when a library gem does not define the class in its metadata" do
      let(:gem_names) { ["example-missing_class"] }
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }

      let(:expected_text) { <<~TEXT.chomp }
        the gem example-missing_class does not define Example::MissingClass::Plugin
      TEXT

      it { expect { libraries }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "when no library gem has the files that the binding gem and the machine gem implement" do
      let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk] }

      it { is_expected.to be_empty }
    end
  end

  describe "#core_implementations" do
    subject { described_class.new(target).core_implementations }

    context "with a target of the host" do
      let(:gem_names) { [] }
      let(:target) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }

      let(:kernel_path) { File.expand_path("../../binding/host/core/object/kernel.rb", __dir__) }
      let(:native_path) { File.expand_path("../../binding/host/core/object/kernel.cpp", __dir__) }

      it { is_expected.to match([kernel_path]) }
      it { expect(File).to exist(native_path) }
    end

    context "with files for the core in the binding gem and the machine gem" do
      let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk] }
      let(:target) { { "name" => "board", "machine" => "example-board", "binding" => "example-first_sdk" } }

      let(:kernel_path) { File.join(binding_directory, "core/object/kernel.rb") }
      let(:clock_path) { File.join(binding_directory, "core/object/kernel/clock.rb") }
      let(:integer_path) { File.join(machine_directory, "core/numeric/integer.rb") }

      it { is_expected.to match([kernel_path, clock_path, integer_path]) }
    end

    context "when the machine gem does not have the core directory" do
      let(:gem_names) { %w[bareruby-machine-missing_class bareruby-binding-example-first_sdk] }
      let(:target) { { "name" => "board", "machine" => "missing_class", "binding" => "example-first_sdk" } }

      let(:kernel_path) { File.join(binding_directory, "core/object/kernel.rb") }
      let(:clock_path) { File.join(binding_directory, "core/object/kernel/clock.rb") }

      it { is_expected.to match([kernel_path, clock_path]) }
    end
  end
end
