# frozen_string_literal: true

require "bareruby/step/build"
require "bundler"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::Step::Build do
  let(:root) { Dir.mktmpdir }
  let(:target) { { "name" => "blink" } }
  let(:adapter) { Object.new }

  before { allow(Bundler).to receive(:root).and_return(root) }

  after { FileUtils.remove_entry(root) }

  describe "#run" do
    subject(:run) { described_class.new(target, adapter).run }

    context "with tools that the adapter cannot install and without build_manifest.yml" do
      before { allow(adapter).to receive(:install_tools).and_raise(BareRuby::Error, "the tools are not available") }

      it { expect { run }.to raise_error(BareRuby::Error, "the tools are not available") }
    end
  end
end
