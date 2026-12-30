# frozen_string_literal: true

require "open3"
require "tmpdir"

module CppCompiler
  # A machine gives the memory between its static data and its stack, and a program on this computer takes an array.
  UNUSED_MEMORY = <<~CPP
    #include "moving.hpp"
    alignas(std::max_align_t) static unsigned char memory[65536];
    unsigned char* BareRuby::moving::unused_start() { return memory; }
    unsigned char* BareRuby::moving::unused_end() { return memory + sizeof(memory); }
  CPP

  def gxx_errors(files)
    Dir.mktmpdir do |directory|
      files.each { |name, content| File.write(File.join(directory, name), content) }
      Open3.capture2e("g++", "-c", "-o", File::NULL, File.join(directory, "main.cpp")).first
    end
  end

  # The messages of g++ take the place of the output when the files do not link into a program.
  def program_output(files, *options)
    files = { "unused_memory.cpp" => UNUSED_MEMORY, **files } if files.key?("moving.hpp")
    Dir.mktmpdir do |directory|
      files.each { |name, content| File.write(File.join(directory, name), content) }
      sources = files.keys.grep(/\.cpp\z/).map { File.join(directory, it) }
      program = File.join(directory, "program")
      messages, status = Open3.capture2e("g++", "-O2", "-flto", *options, "-o", program, *sources)
      status.success? ? Open3.capture2e(program).first : messages
    end
  end
end
