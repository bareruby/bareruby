# frozen_string_literal: true

require "bareruby/binding/host"
require "fileutils"
require "open3"
require "tmpdir"

RSpec.describe BareRuby::Binding::Host do
  describe "#cxx_command" do
    subject { described_class.new.cxx_command(Object.new) }

    it { is_expected.to match(["g++"]) }
  end

  describe "#build" do
    subject(:build) do
      described_class.new.build(Object.new, generated_sources:, native_sources:, include_directory:, work_directory:)
    end

    let(:directory) { Dir.mktmpdir }
    let(:include_directory) { File.join(directory, "compile") }
    let(:native_directory) { File.join(directory, "native") }
    let(:work_directory) { File.join(directory, "build") }
    let(:generated_sources) { [File.join(include_directory, "main.cpp")] }
    let(:native_sources) { [File.join(native_directory, "kernel.cpp")] }
    let(:program) { File.join(work_directory, "main") }
    let(:header) { "int answer();\n" }
    let(:native_source) { <<~CPP }
      #include "kernel.native.hpp"
      int answer() { return 42; }
    CPP

    before do
      FileUtils.mkdir_p([include_directory, native_directory, work_directory])
      File.write(File.join(include_directory, "kernel.native.hpp"), header)
      File.write(generated_sources.first, main_source)
      File.write(native_sources.first, native_source)
    end

    after { FileUtils.remove_entry(directory) }

    context "with a generated source that calls a function of a native source" do
      let(:main_source) { <<~CPP }
        #include <cstdio>
        #include "kernel.native.hpp"
        int main() { std::printf("%d\\n", answer()); }
      CPP

      it { is_expected.to match([program]) }
      it { expect(Open3.capture2e(*build).first).to eq("42\n") }
    end

    context "with a source that g++ cannot compile" do
      let(:main_source) { "int main() { return unknown_name; }\n" }

      it { expect { build }.to raise_error(BareRuby::Error, /\Ag\+\+ cannot build the program:\n.*unknown_name/m) }
    end

    context "with a source that g++ warns about" do
      let(:main_source) { <<~CPP }
        #warning "check this program"
        int main() {}
      CPP

      it { expect { build }.to output(/#warning "check this program"/).to_stderr }
    end

    context "without g++ in PATH" do
      around do |example|
        path = ENV.fetch("PATH")
        ENV["PATH"] = directory
        example.run
        ENV["PATH"] = path
      end

      let(:main_source) { "int main() {}\n" }

      it { expect { build }.to raise_error(BareRuby::Error, "the host binding needs g++, which was not found in PATH") }
    end
  end
end
