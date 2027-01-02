# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/cpp_compiler"

RSpec.describe BareRuby::Compiler::Pipeline do
  include CppCompiler

  describe "#run" do
    subject(:output) { program_output({ **files, **core_functions, "led.cpp" => functions }) }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before do
      File.write("led.rb", library)
      File.write("led_write.rb", implementation)
      File.write("main.rb", source)
    end

    let(:core_sources) { Dir.glob(File.expand_path("../../../../../core/**/*.cpp", __dir__)) }
    let(:core_functions) { core_sources.to_h { ["core_#{File.basename(it)}", File.read(it)] } }
    let(:libraries) { { "led" => %w[led.rb led_write.rb] } }
    let(:inputs) { { entry_point: "main.rb", core_implementations: [], libraries:, int_width: 32 } }
    let(:files) { described_class.new(**inputs).run.result }
    let(:implementation) { "" }
    let(:functions) { "" }

    context "with a class whose method a second file implements with a C++ function" do
      let(:library) { <<~RUBY }
        class Led
          def on = write(true)
        end
      RUBY
      let(:implementation) { <<~RUBY }
        class Led
          Primitive.native_def :write, function: :write, returns: nil, parameters: { level: Bool }
        end
      RUBY
      let(:functions) { <<~CPP }
        #include <cstdio>
        #include "led_write.native.hpp"
        void BareRuby::Led::write(bool level) { std::puts(level ? "on" : "off"); }
      CPP
      let(:source) { <<~RUBY }
        require "led"
        led = Led.new
        led.on
        led.write(false)
      RUBY

      it { is_expected.to eq("on\noff\n") }
    end

    context "with statements before and after the require" do
      let(:library) { <<~RUBY }
        x = 2
        puts x
        $level = $level + 10
      RUBY
      let(:source) { <<~RUBY }
        x = 1
        $level = 5
        puts x
        require "led"
        puts x
        puts $level
        require "led"
      RUBY

      it { is_expected.to eq("1\n2\n1\n15\n") }
    end

    context "with methods, constants and instance variables of the main object in the library" do
      let(:library) { <<~RUBY }
        PIN = 25
        @count = 3
        def next_pin(pin) = pin + 1
      RUBY
      let(:source) { <<~RUBY }
        require "led"
        puts next_pin(PIN)
        puts 0 if @count.nil?
        puts 1 unless @count.nil?
      RUBY

      it { is_expected.to eq("26\n1\n") }
    end

    context "with a return at the top level of the library" do
      let(:library) { <<~RUBY }
        puts 1
        return if $skip
        puts 2
      RUBY
      let(:source) { <<~RUBY }
        $skip = false
        $skip = true
        require "led"
        puts 3
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with a return in a block at the top level of the library" do
      let(:library) { <<~RUBY }
        def twice
          yield 1
          yield 2
        end
        twice do |n|
          puts n
          return if $skip
        end
        puts 9
      RUBY
      let(:source) { <<~RUBY }
        $skip = false
        $skip = true
        require "led"
        puts 3
      RUBY

      it { is_expected.to eq("1\n3\n") }
    end

    context "with a library that always returns and a loop before it that keeps an object of its first run" do
      let(:library) { "return\n" }
      let(:source) { <<~RUBY }
        class Led
          attr_reader :pin
          def initialize(pin) = @pin = pin
        end
        i = 0
        first = nil
        while i < 3
          led = Led.new(i)
          first = led if i == 0
          i += 1
        end
        require "led"
        puts first.pin if first
      RUBY

      it { is_expected.to eq("0\n") }
    end

    context "with a library that requires another library" do
      let(:libraries) { { "led" => %w[led.rb], "pin" => %w[led_write.rb] } }
      let(:library) { <<~RUBY }
        puts 1
        require "pin"
        puts 3
      RUBY
      let(:implementation) { "puts 2\n" }
      let(:source) { <<~RUBY }
        require "led"
        require "pin"
        puts 4
      RUBY

      it { is_expected.to eq("1\n2\n3\n4\n") }
    end

    context "with an object that the library keeps in a global variable" do
      let(:library) { <<~RUBY }
        class Led
          def initialize(pin)
            @pin = pin
          end

          def pin = @pin
        end
        led = Led.new(7)
        $led = led
      RUBY
      let(:source) { <<~RUBY }
        $led = nil
        require "led"
        other = Led.new(8)
        led = $led
        puts led.pin if led
        puts other.pin
      RUBY

      it { is_expected.to eq("7\n8\n") }
    end
  end
end
