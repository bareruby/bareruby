# frozen_string_literal: true

require "bareruby/command/target/list"

RSpec.describe BareRuby::Command::Target::List do
  describe "#run" do
    subject(:run) { described_class.new([]).run }

    let(:gems_directory) { File.expand_path("../../../fixtures/gems", __dir__) }
    let(:gem_directories) { gem_names.map { |name| File.join(gems_directory, name) } }
    let(:gemspec_paths) { gem_names.map { |name| File.join(gems_directory, name, "#{name}.gemspec") } }
    let(:gemspecs) { gemspec_paths.map { |path| Gem::Specification.load(path) } }

    before do
      allow(Gem).to receive(:loaded_specs).and_return(gemspecs.to_h { |gemspec| [gemspec.name, gemspec] })
      $LOAD_PATH.unshift(*gem_directories.map { |directory| File.join(directory, "lib") })
      $stdout = StringIO.new
      $stderr = StringIO.new
    end

    after do
      $LOAD_PATH.shift(gem_directories.size)
      $stdout = STDOUT
      $stderr = STDERR
    end

    context "without machine gems" do
      let(:gem_names) { [] }

      let(:expected_text) { <<~TEXT }
        MACHINE  BINDING
        host     host
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "with a machine gem that supports two bindings" do
      let(:gem_names) { ["bareruby-machine-example-board"] }

      let(:expected_text) { <<~TEXT }
        MACHINE        BINDING
        host           host
        example-board  example-first_sdk
        example-board  example-second_sdk
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "with a machine gem that does not define the class in its metadata" do
      let(:gem_names) { ["bareruby-machine-missing_class"] }

      let(:expected_text) { <<~TEXT }
        MACHINE  BINDING
        host     host
      TEXT
      let(:expected_warning) { <<~TEXT }
        bareruby: warning: the gem bareruby-machine-missing_class does not define BareRuby::Machine::MissingClass::Plugin
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
      it { expect { run }.to output(expected_warning).to_stderr }
    end
  end
end
