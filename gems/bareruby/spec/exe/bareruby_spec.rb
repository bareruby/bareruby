# frozen_string_literal: true

require "open3"

RSpec.describe "exe/bareruby" do
  let(:gem_directory) { File.expand_path("../..", __dir__) }

  describe "the process" do
    subject(:result) { Open3.capture2e(RbConfig.ruby, File.join(gem_directory, "exe/bareruby"), *argv) }

    context "with --version" do
      let(:argv) { ["--version"] }

      it { expect(result.first).to eq("bareruby #{BareRuby::VERSION}\n") }
      it { expect(result.last.exitstatus).to eq(0) }
    end

    context "with a command that does not exist" do
      let(:argv) { ["unknown"] }

      it { expect(result.first).to eq(BareRuby::CLI::USAGE) }
      it { expect(result.last.exitstatus).to eq(1) }
    end
  end

  describe "the executables of the gemspec" do
    subject { Gem::Specification.load(File.join(gem_directory, "bareruby.gemspec")).executables }

    it { is_expected.to match(["bareruby"]) }
  end
end
