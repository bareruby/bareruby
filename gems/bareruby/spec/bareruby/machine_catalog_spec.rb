# frozen_string_literal: true

require "bareruby/machine_catalog"

RSpec.describe BareRuby::MachineCatalog do
  describe "#machines" do
    subject(:machines) { described_class.new.machines }

    let(:gems_directory) { File.expand_path("../fixtures/gems", __dir__) }
    let(:gemspec_paths) { gem_names.map { |name| File.join(gems_directory, name, "#{name}.gemspec") } }
    let(:gemspecs) { gemspec_paths.map { |path| Gem::Specification.load(path) } }

    before do
      allow(Gem).to receive(:loaded_specs).and_return(gemspecs.to_h { |gemspec| [gemspec.name, gemspec] })
      $stderr = StringIO.new
    end

    after { $stderr = STDERR }

    context "with a gem that is not a machine gem" do
      let(:gemspecs) { [Gem::Specification.new("example", "0.1.0")] }

      it { is_expected.to match(["host"]) }
    end

    context "with machine gems" do
      let(:gem_names) { %w[bareruby-machine-missing_class bareruby-machine-example-board] }

      it { is_expected.to match(%w[host example-board missing_class]) }
      it { expect { machines }.not_to output.to_stderr }
    end

    context "with a machine gem whose name does not start with bareruby-machine-" do
      let(:gem_names) { ["example-machine"] }

      let(:expected_text) { <<~TEXT }
        bareruby: warning: the gem example-machine is not listed because its name does not start with bareruby-machine-
      TEXT

      it { is_expected.to match(["host"]) }
      it { expect { machines }.to output(expected_text).to_stderr }
    end
  end
end
