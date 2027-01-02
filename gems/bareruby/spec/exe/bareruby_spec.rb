# frozen_string_literal: true

require "fileutils"
require "open3"
require "support/pseudo_terminal"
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
    subject(:result) do
      Bundler.with_unbundled_env { Open3.capture2e(environment, *command, *options, chdir: app_directory) }
    end

    let(:environment) { {} }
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

    context "with a path that is not ASCII in the C locale" do
      let(:environment) { { "LC_ALL" => "C" } }
      let(:options) { %w[--name simulator --machine host --app-root-file app/光.rb] }

      let(:expected_yaml) { <<~YAML }
        ---
        targets:
        - name: simulator
          machine: host
          binding: host
          app_root_file: app/光.rb
          boards: []
      YAML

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

  describe "the process of target add in a terminal" do
    subject(:result) do
      Bundler.with_unbundled_env { PseudoTerminal.capture2e(*command, *options, stdin_data:, chdir: directory) }
    end

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "add"] }
    let(:directory) { Dir.mktmpdir }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
      gem "bareruby-machine-example-board", path: "#{gem_directory}/spec/fixtures/gems/bareruby-machine-example-board"
    RUBY

    before do
      FileUtils.mkdir_p(File.dirname(target_file_path))
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, "---\ntargets: []\n")
    end

    after { FileUtils.remove_entry(directory) }

    context "without options" do
      let(:options) { [] }
      let(:stdin_data) { "1\nsimulator\n\n" }

      let(:expected_text) { <<~TEXT }
        Which machine do you use?
          1. host (try without a board)
          2. example-board
        Enter a number: Name of the target: File to run [app/main.rb]: Added this target to config/target.yml:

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

    context "without --app-root-file" do
      let(:options) { %w[--name simulator --machine host] }
      let(:stdin_data) { "app/blink.rb\n" }

      let(:expected_text) { <<~TEXT }
        File to run [app/main.rb]: Added this target to config/target.yml:

        - name: simulator
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards: []
      TEXT

      it { expect(result.first).to eq(expected_text) }
    end

    context "with a machine that supports two bindings" do
      let(:binding_gem_directory) { "#{gem_directory}/spec/fixtures/gems/bareruby-binding-example-first_sdk" }
      let(:binding_line) { "gem \"bareruby-binding-example-first_sdk\", path: \"#{binding_gem_directory}\"\n" }
      let(:options) { [] }
      let(:stdin_data) { "2\n1\nblink\n\n" }

      before { File.write(File.join(directory, "Gemfile"), gemfile + binding_line) }

      let(:expected_text) { <<~TEXT }
        Which machine do you use?
          1. host (try without a board)
          2. example-board
        Enter a number: Which binding do you use?
          1. example-first_sdk
          2. example-second_sdk
        Enter a number: Name of the target: File to run [app/main.rb]: Added this target to config/target.yml:

        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/main.rb
          boards: []
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
    end

    context "with the choice of a binding gem that is not in the Gemfile" do
      let(:options) { %w[--machine example-board] }
      let(:stdin_data) { "2\n" }

      let(:expected_text) { <<~TEXT }
        Which binding do you use?
          1. example-first_sdk
          2. example-second_sdk
        Enter a number: bareruby: the gem bareruby-binding-example-second_sdk is not in the bundle.
        The target needs it for the binding example-second_sdk.
        Add this line to Gemfile, then run `bundle install`:

          gem "bareruby-binding-example-second_sdk"
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end

    context "with a machine gem that is not in the Gemfile" do
      let(:options) { %w[--machine other-board] }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        bareruby: the gem bareruby-machine-other-board is not in the bundle.
        The target needs it for the machine other-board.
        Add this line to Gemfile, then run `bundle install`:

          gem "bareruby-machine-other-board"
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end

    context "with an answer that names cannot use" do
      let(:options) { %w[--machine host --app-root-file app/main.rb] }
      let(:stdin_data) { "Simulator\n" }

      let(:expected_text) { <<~TEXT }
        Name of the target: bareruby: the target name "Simulator" cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
      it { expect { result }.not_to(change { File.read(target_file_path) }) }
    end
  end

  describe "the process of target edit without bundle exec" do
    subject(:result) do
      Bundler.with_unbundled_env { Open3.capture2e(environment, *command, *options, chdir: app_directory) }
    end

    let(:environment) { {} }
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

    context "with a path that is not ASCII in the C locale" do
      let(:environment) { { "LC_ALL" => "C" } }
      let(:options) { %w[--target blink --app-root-file app/光.rb] }
      let(:text) { <<~YAML }
        ---
        targets:
        - name: blink
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards: []
      YAML

      it { expect { result }.to change { File.read(target_file_path) }.to(text.sub("app/blink.rb", "app/光.rb")) }
    end
  end

  describe "the process of target edit in a terminal" do
    subject(:result) do
      Bundler.with_unbundled_env { PseudoTerminal.capture2e(*command, *options, stdin_data:, chdir: directory) }
    end

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "edit"] }
    let(:directory) { Dir.mktmpdir }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
    RUBY
    let(:text) { <<~YAML }
      ---
      targets:
      - name: simulator
        machine: host
        binding: host
        app_root_file: app/main.rb
        boards: []
      - name: blink
        machine: host
        binding: host
        app_root_file: app/blink.rb
        boards: []
    YAML

    before do
      FileUtils.mkdir_p(File.dirname(target_file_path))
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, text)
    end

    after { FileUtils.remove_entry(directory) }

    context "without --target" do
      let(:options) { %w[--name fade] }
      let(:stdin_data) { "2\n" }

      let(:expected_text) { <<~TEXT }
        Which target do you edit?
          1. simulator
          2. blink
        Enter a number: Changed this target in config/target.yml:

        - name: fade
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards: []
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.to change { File.read(target_file_path) }.to(text.sub("name: blink", "name: fade")) }
    end

    context "without options" do
      let(:options) { [] }
      let(:stdin_data) { "2\nfade\napp/fade.rb\n" }

      let(:expected_text) { <<~TEXT }
        Which target do you edit?
          1. simulator
          2. blink
        Enter a number: Name of the target [blink]: File to run [app/blink.rb]: Changed this target in config/target.yml:

        - name: fade
          machine: host
          binding: host
          app_root_file: app/fade.rb
          boards: []
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
    end

    context "without --name and --app-root-file and with an empty line for the name" do
      let(:options) { %w[--target blink] }
      let(:stdin_data) { "\napp/fade.rb\n" }

      it { expect { result }.to change { File.read(target_file_path) }.to(text.sub("app/blink.rb", "app/fade.rb")) }
    end

    context "without --name and --app-root-file and with empty lines for both" do
      let(:options) { %w[--target blink] }
      let(:stdin_data) { "\n\n" }

      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.not_to(change { File.read(target_file_path) }) }
    end

    context "without --name and --app-root-file and with the name of another target" do
      let(:options) { %w[--target blink] }
      let(:stdin_data) { "simulator\n\n" }

      let(:expected_text) { <<~TEXT }
        Name of the target [blink]: File to run [app/blink.rb]: bareruby: the target name simulator is already used.
        Use a different name for each target.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect { result }.not_to(change { File.read(target_file_path) }) }
    end

    context "without targets in config/target.yml" do
      let(:text) { "---\ntargets: []\n" }
      let(:options) { %w[--name fade] }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        bareruby: no targets are registered in config/target.yml.
        Run `bareruby target add` to register a target.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end

    context "without a value for targets in config/target.yml" do
      let(:text) { "---\ntargets:\n" }
      let(:options) { %w[--name fade] }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        bareruby: no targets are registered in config/target.yml.
        Run `bareruby target add` to register a target.
      TEXT

      it { expect(result.first).to eq(expected_text) }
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

  describe "the process of target remove in a terminal" do
    subject(:result) do
      Bundler.with_unbundled_env { PseudoTerminal.capture2e(*command, *options, stdin_data:, chdir: directory) }
    end

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "target", "remove"] }
    let(:directory) { Dir.mktmpdir }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
    RUBY
    let(:text) { <<~YAML }
      ---
      targets:
      - name: simulator
        machine: host
        binding: host
        app_root_file: app/main.rb
        boards: []
      - name: blink
        machine: host
        binding: host
        app_root_file: app/blink.rb
        boards: []
    YAML

    before do
      FileUtils.mkdir_p(File.dirname(target_file_path))
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, text)
    end

    after { FileUtils.remove_entry(directory) }

    context "without --target" do
      let(:options) { [] }
      let(:stdin_data) { "1\n" }

      let(:expected_text) { <<~TEXT }
        Which target do you remove?
          1. simulator
          2. blink
        Enter a number: Removed this target from config/target.yml:

        - name: simulator
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      TEXT
      let(:expected_yaml) { <<~YAML }
        ---
        targets:
        - name: blink
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards: []
      YAML

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.to change { File.read(target_file_path) }.to(expected_yaml) }
    end

    context "with --target" do
      let(:options) { %w[--target blink] }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        Removed this target from config/target.yml:

        - name: blink
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards: []
      TEXT

      it { expect(result.first).to eq(expected_text) }
    end

    context "without targets in config/target.yml" do
      let(:text) { "---\ntargets: []\n" }
      let(:options) { [] }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        bareruby: no targets are registered in config/target.yml.
        Run `bareruby target add` to register a target.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
    end

    context "without a value for targets in config/target.yml" do
      let(:text) { "---\ntargets:\n" }
      let(:options) { [] }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        bareruby: no targets are registered in config/target.yml.
        Run `bareruby target add` to register a target.
      TEXT

      it { expect(result.first).to eq(expected_text) }
    end
  end

  describe "the process with Ctrl+C during a question in a terminal" do
    subject(:result) do
      Bundler.with_unbundled_env do
        PseudoTerminal.capture2e_with_interrupt(*command, *argv, question:, stdin_data:, chdir: directory)
      end
    end

    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), File.join(gem_directory, "exe/bareruby")] }
    let(:directory) { Dir.mktmpdir }
    let(:target_file_path) { File.join(directory, "config/target.yml") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
    RUBY
    let(:text) { <<~YAML }
      ---
      targets:
      - name: blink
        machine: host
        binding: host
        app_root_file: app/blink.rb
        boards: []
    YAML

    before do
      FileUtils.mkdir_p(File.dirname(target_file_path))
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(target_file_path, text)
    end

    after { FileUtils.remove_entry(directory) }

    context "with target add and the answers to the questions before the last one" do
      let(:argv) { %w[target add] }
      let(:stdin_data) { "1\nsimulator\n" }
      let(:question) { "File to run [app/main.rb]: " }

      let(:expected_text) { <<~TEXT }
        Which machine do you use?
          1. host (try without a board)
        Enter a number: Name of the target: File to run [app/main.rb]:#{" "}
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(130) }
      it { expect { result }.not_to(change { File.read(target_file_path) }) }
    end

    context "with target edit and the answers to the questions before the last one" do
      let(:argv) { %w[target edit] }
      let(:stdin_data) { "1\nfade\n" }
      let(:question) { "File to run [app/blink.rb]: " }

      it { expect { result }.not_to(change { File.read(target_file_path) }) }
    end

    context "with target remove" do
      let(:argv) { %w[target remove] }
      let(:stdin_data) { "" }
      let(:question) { "Enter a number: " }

      it { expect { result }.not_to(change { File.read(target_file_path) }) }
    end
  end

  describe "the process of build without bundle exec" do
    subject(:result) { Bundler.with_unbundled_env { Open3.capture2e(*command, *options, chdir: app_directory) } }

    let(:executable) { File.join(gem_directory, "exe/bareruby") }
    let(:command) { [RbConfig.ruby, "-I", File.join(gem_directory, "lib"), executable, "build"] }
    let(:directory) { Dir.mktmpdir }
    let(:app_directory) { File.join(directory, "app") }
    let(:gemfile) { <<~RUBY }
      source "https://rubygems.org"

      gem "bareruby", path: "#{gem_directory}"
      gem "bareruby-compiler", path: "#{File.expand_path("../bareruby-compiler", gem_directory)}"
    RUBY
    let(:text) { <<~YAML }
      ---
      targets:
      - name: simulator
        machine: host
        binding: host
        app_root_file: app/main.rb
        boards: []
      - name: blink
        machine: host
        binding: host
        app_root_file: app/blink.rb
        boards: []
    YAML
    let(:manifest) { <<~YAML }
      ---
      generated_sources:
      - main.cpp
      native_sources: []
    YAML
    let(:main_source) { <<~CPP }
      #include <cstdio>
      int main() { std::puts("LED on"); }
    CPP
    let(:compile_directories) { %w[simulator blink].map { File.join(directory, ".bareruby/compile", it) } }

    before do
      FileUtils.mkdir_p([app_directory, File.join(directory, "config"), *compile_directories])
      File.write(File.join(directory, "Gemfile"), gemfile)
      File.write(File.join(directory, "config/target.yml"), text)
      compile_directories.each do |compile_directory|
        File.write(File.join(compile_directory, "main.cpp"), main_source)
        File.write(File.join(compile_directory, "build_manifest.yml"), manifest)
      end
    end

    after { FileUtils.remove_entry(directory) }

    context "without --target" do
      let(:options) { [] }

      let(:expected_text) { <<~TEXT }
        Created build/simulator/main
        Created build/blink/main
      TEXT
      let(:expected_programs) { %w[build/blink/main build/simulator/main] }

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(0) }
      it { expect { result }.to change { Dir.glob("build/*/*", base: directory) }.to(expected_programs) }
    end

    context "with --target" do
      let(:options) { %w[--target blink] }

      it { expect { result }.to change { Dir.glob("build/*/*", base: directory) }.to(["build/blink/main"]) }
    end

    context "with a name that no target has after the name of a target" do
      let(:options) { %w[--target blink --target led] }

      let(:expected_text) { <<~TEXT }
        bareruby: targets not found in config/target.yml: led
        Registered targets: simulator, blink
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
      it { expect { result }.not_to(change { Dir.glob("build/*", base: directory) }) }
    end

    context "without build_manifest.yml of the second target" do
      let(:options) { [] }

      before { File.delete(File.join(compile_directories.last, "build_manifest.yml")) }

      let(:expected_text) { <<~TEXT }
        bareruby: the target blink is not compiled.
        Run `bareruby compile --target blink` before the build.
      TEXT

      it { expect(result.first).to include(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
      it { expect { result }.to change { Dir.glob("build/*/*", base: directory) }.to(["build/simulator/main"]) }
    end

    context "with the name ../app that a user wrote by hand" do
      let(:options) { [] }
      let(:text) { <<~YAML }
        ---
        targets:
        - name: ../app
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      YAML
      let(:compile_directories) { [File.join(directory, ".bareruby/app")] }

      before { FileUtils.mkdir_p([File.join(directory, ".bareruby/compile"), File.join(directory, "build")]) }

      let(:expected_text) { <<~TEXT }
        bareruby: the target name "../app" in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect(result.first).to eq(expected_text) }
      it { expect(result.last.exitstatus).to eq(1) }
      it { expect { result }.not_to(change { Dir.children(app_directory) }) }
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
        Created blink/.gitignore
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
