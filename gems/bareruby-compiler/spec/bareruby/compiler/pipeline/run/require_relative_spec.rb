# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pipeline do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, **core_functions }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before do
      File.write("sensor.rb", sensor)
      File.write("main.rb", source)
    end

    let(:core_sources) { Dir.glob(File.expand_path("../../../../../core/**/*.cpp", __dir__)) }
    let(:core_functions) { core_sources.to_h { ["core_#{File.basename(it)}", File.read(it)] } }
    let(:inputs) { { entry_point: "main.rb", core_implementations: [], libraries: {}, int_width: 32 } }
    let(:files) { described_class.new(**inputs).run.result }

    context "with a class and statements in the required file" do
      let(:sensor) { <<~RUBY }
        class Sensor
          def read = 21
        end
        puts 2
      RUBY
      let(:source) { <<~RUBY }
        puts 1
        require_relative "sensor"
        puts Sensor.new.read
      RUBY

      it { is_expected.to eq("1\n2\n21\n") }
    end

    context "with a file that requires the entry point" do
      let(:sensor) { <<~RUBY }
        puts 2
        require_relative "main"
      RUBY
      let(:source) { <<~RUBY }
        puts 1
        require_relative "sensor"
        puts 3
      RUBY

      # CRuby does not count the entry point as a required file, so it runs the statements again.
      it { is_expected.to eq("1\n2\n1\n3\n3\n") }
    end
  end
end
