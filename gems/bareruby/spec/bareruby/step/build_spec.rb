# frozen_string_literal: true

require "bareruby/step/build"
require "bundler"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::Step::Build do
  let(:root) { Dir.mktmpdir }
  let(:target) { { "name" => "blink" } }
  let(:adapter) { Object.new }

  let(:compile_directory) { File.join(root, ".bareruby/compile/blink") }
  let(:manifest_path) { File.join(compile_directory, "build_manifest.yml") }
  let(:kernel_cpp) { "/gems/bareruby-compiler-0.2.0/core/object/kernel.cpp" }
  let(:integer_cpp) { "/gems/bareruby-compiler-0.2.0/core/numeric/integer.cpp" }
  let(:manifest) { <<~YAML }
    ---
    generated_sources:
    - main.cpp
    - tasks.cpp
    native_sources:
    - "#{kernel_cpp}"
    - "#{integer_cpp}"
  YAML

  before do
    allow(Bundler).to receive(:root).and_return(root)
    allow(adapter).to receive_messages(install_tools: nil, build: [])
    FileUtils.mkdir_p(compile_directory)
    File.write(manifest_path, manifest)
  end

  after { FileUtils.remove_entry(root) }

  describe "#run" do
    subject(:run) { described_class.new(target, adapter).run }

    context "with tools that the adapter cannot install and without build_manifest.yml" do
      before do
        allow(adapter).to receive(:install_tools).and_raise(BareRuby::Error, "the tools are not available")
        File.delete(manifest_path)
      end

      it { expect { run }.to raise_error(BareRuby::Error, "the tools are not available") }
    end

    context "without build_manifest.yml" do
      before { File.delete(manifest_path) }

      let(:expected_text) { <<~TEXT.chomp }
        the target blink is not compiled.
        Run `bareruby compile --target blink` before the build.
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end
  end

  describe "the files of Adapter#build after #run" do
    subject(:paths) { described_class.new(target, adapter).run }

    let(:work_directory) { File.join(root, ".bareruby/build/blink") }
    let(:program) { File.join(work_directory, "main") }
    let(:map) { File.join(work_directory, "main.map") }

    before do
      allow(adapter).to receive(:build) do
        File.write(program, "the program", perm: 0o755)
        File.write(map, "the map")
        [program, map]
      end
    end

    it { is_expected.to match([File.join(root, "build/blink/main"), File.join(root, "build/blink/main.map")]) }
    it { expect(paths.map { File.read(it) }).to match(["the program", "the map"]) }
    it { expect(paths.map { File.executable?(it) }).to match([true, false]) }
  end

  describe "the arguments of Adapter#build in #run" do
    subject { arguments }

    let(:arguments) { {} }

    before do
      allow(adapter).to receive(:build) do |**options|
        arguments.update(options)
        []
      end
      described_class.new(target, adapter).run
    end

    it { is_expected.to include(generated_sources: %w[main.cpp tasks.cpp].map { File.join(compile_directory, it) }) }
    it { is_expected.to include(native_sources: [kernel_cpp, integer_cpp]) }
    it { is_expected.to include(include_directory: compile_directory) }
    it { is_expected.to include(work_directory: File.join(root, ".bareruby/build/blink")) }
  end

  describe "the files in build/ after #run" do
    subject { Dir.glob("**/*", base: File.join(root, "build")) }

    before do
      FileUtils.mkdir_p(File.join(root, "build/blink"))
      File.write(File.join(root, "build/blink/old"), "")
    end

    context "without build_manifest.yml" do
      before do
        File.delete(manifest_path)
        described_class.new(target, adapter).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to contain_exactly("blink", "blink/old") }
    end

    context "with an old file that the adapter does not build again" do
      before { described_class.new(target, adapter).run }

      it { is_expected.to contain_exactly("blink") }
    end

    context "with a file of another target and an empty name that a user wrote by hand" do
      let(:target) { { "name" => "" } }
      let(:compile_directory) { File.join(root, ".bareruby/compile") }

      before { described_class.new(target, adapter).run }

      it { is_expected.to contain_exactly("blink", "blink/old") }
    end

    context "with an adapter that cannot build the program" do
      before do
        allow(adapter).to receive(:build).and_raise(BareRuby::Error, "the program has an error")
        described_class.new(target, adapter).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to be_empty }
    end
  end

  describe "the files in .bareruby/build/ after #run" do
    subject { Dir.glob("**/*", base: File.join(root, ".bareruby/build")) }

    context "with a file of the previous build" do
      before do
        FileUtils.mkdir_p(File.join(root, ".bareruby/build/blink"))
        File.write(File.join(root, ".bareruby/build/blink/main.o"), "")
        described_class.new(target, adapter).run
      end

      it { is_expected.to contain_exactly("blink", "blink/main.o") }
    end
  end

  describe "the files in app/ after #run" do
    subject { Dir.children(File.join(root, "app")) }

    before do
      FileUtils.mkdir_p(File.join(root, "app"))
      File.write(File.join(root, "app/main.rb"), "")
    end

    context "with the name ../app that a user wrote by hand" do
      let(:target) { { "name" => "../app" } }
      let(:compile_directory) { File.join(root, ".bareruby/app") }

      before do
        FileUtils.mkdir_p([File.join(root, "build"), File.join(root, ".bareruby/compile")])
        described_class.new(target, adapter).run
      end

      it { is_expected.to contain_exactly("main.rb") }
    end
  end
end
