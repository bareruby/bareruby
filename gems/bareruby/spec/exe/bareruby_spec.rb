# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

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

  describe "the process of target list without bundle exec" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, chdir: directory) } }

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "list"] }
    let(:directory) { Dir.mktmpdir }

    after { FileUtils.remove_entry(directory) }

    context "with a machine gem in the Gemfile of the directory" do
      let(:gemfile) { <<~RUBY }
        source "https://rubygems.org"

        gem "bareruby", path: "#{gem_directory}"
        gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
        gem "bareruby-machine-example-board", path: "#{gem_directory}/spec/fixtures/gems/bareruby-machine-example-board"
      RUBY

      before { File.write(File.join(directory, "Gemfile"), gemfile) }

      let(:expected_text) { <<~TEXT }
        MACHINE        BINDING
        host           host
        example-board  example-first_sdk
        example-board  example-second_sdk
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
    end

    context "without a Gemfile" do
      let(:expected_text) { <<~TEXT }
        bareruby: no Gemfile was found in this directory or the directories above it. Run this command inside a project.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end

    context "with a gem that is not installed in the Gemfile of the directory" do
      let(:gemfile) { <<~RUBY }
        source "https://rubygems.org"

        gem "bareruby-machine-not_installed"
      RUBY

      before { File.write(File.join(directory, "Gemfile"), gemfile) }

      let(:expected_text) { <<~TEXT }
        bareruby: Could not find gem 'bareruby-machine-not_installed' in locally installed gems.
        Run `bundle install` to install the gems of the project.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end
  end

  describe "the process of target add without bundle exec" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, *options, chdir: app_directory) } }

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "add"] }
    let(:directory) { Dir.mktmpdir }
    let(:app_directory) { File.join(directory, "app") }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
      gem "bareruby-machine-example-board", path: "#{gem_directory}/spec/fixtures/gems/bareruby-machine-example-board"
    RUBY

    before do
      FileUtils.mkdir_p([app_directory, File.dirname(target_file_path)])
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, "---\ntargets: []\n")
    end

    after { FileUtils.remove_entry(directory) }

    context "with the host machine in a directory below the project" do
      let(:options) { %w[--name simulator --machine host --app-root-file app/main.rb] }

      let(:expected_text) { <<~TEXT }
        Added this target to config/target.yml:

        - name: simulator
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      TEXT
      let(:expected_yaml) { <<~YAML }
        ---
        targets:
        - name: simulator
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      YAML

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.to change { File.read(target_file_path) }.to(expected_yaml) }
    end

    context "with a binding gem that is not in the Gemfile" do
      let(:machine_options) { %w[--machine example-board --binding example-first_sdk] }
      let(:options) { ["--name", "blink", *machine_options, "--app-root-file", "app/main.rb"] }

      let(:expected_text) { <<~TEXT }
        bareruby: the gem bareruby-binding-example-first_sdk is not in the bundle.
        The target blink needs it for the binding example-first_sdk.
        Add this line to Gemfile, then run `bundle install`:

          gem "bareruby-binding-example-first_sdk", "~> 0.1"
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end
  end

  describe "the process of target edit without bundle exec" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, *options, chdir: app_directory) } }

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "edit"] }
    let(:directory) { Dir.mktmpdir }
    let(:app_directory) { File.join(directory, "app") }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
    RUBY

    before do
      FileUtils.mkdir_p([app_directory, File.dirname(target_file_path)])
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, text)
    end

    after { FileUtils.remove_entry(directory) }

    context "with a target whose gems are not in the Gemfile" do
      let(:options) { %w[--target blink --name fade --app-root-file app/fade.rb] }
      let(:text) { <<~YAML }
        ---
        targets:
        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/blink.rb
          boards:
          - blink_01
      YAML

      let(:expected_text) { <<~TEXT }
        Changed this target in config/target.yml:

        - name: fade
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/fade.rb
          boards:
          - blink_01
      TEXT
      let(:expected_yaml) { <<~YAML }
        ---
        targets:
        - name: fade
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/fade.rb
          boards:
          - blink_01
      YAML

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.to change { File.read(target_file_path) }.to(expected_yaml) }
    end
  end

  describe "the process of target remove without bundle exec" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, *options, chdir: app_directory) } }

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "remove"] }
    let(:directory) { Dir.mktmpdir }
    let(:app_directory) { File.join(directory, "app") }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
    RUBY

    before do
      FileUtils.mkdir_p([app_directory, File.dirname(target_file_path)])
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, text)
    end

    after { FileUtils.remove_entry(directory) }

    context "with a target whose gems are not in the Gemfile" do
      let(:options) { %w[--target blink] }
      let(:text) { <<~YAML }
        ---
        targets:
        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/main.rb
          boards: []
      YAML

      let(:expected_text) { <<~TEXT }
        Removed this target from config/target.yml:

        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/main.rb
          boards: []
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.to change { File.read(target_file_path) }.to("---\ntargets: []\n") }
    end
  end

  describe "the process of new without bundle exec" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, chdir: directory) } }

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "new", "blink"] }
    let(:directory) { Dir.mktmpdir }

    after { FileUtils.remove_entry(directory) }

    context "without a Gemfile" do
      let(:expected_text) { <<~TEXT }
        Created blink/Gemfile
        Created blink/app/main.rb
        Created blink/config/target.yml

        Next steps:
          cd blink
          bundle install
          bareruby target add
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
    end
  end

  describe "the executables of the gemspec" do
    subject { Gem::Specification.load(File.join(gem_directory, "bareruby.gemspec")).executables }

    it { is_expected.to match(["bareruby"]) }
  end
end
