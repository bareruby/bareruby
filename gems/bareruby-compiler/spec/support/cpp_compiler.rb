# frozen_string_literal: true

require "open3"
require "tmpdir"

module CppCompiler
  def gxx_errors(files)
    Dir.mktmpdir do |directory|
      files.each { |name, content| File.write(File.join(directory, name), content) }
      Open3.capture2e("g++", "-c", "-o", File::NULL, File.join(directory, "main.cpp")).first
    end
  end

  # The messages of g++ take the place of the output when the files do not link into a program.
  def program_output(files)
    Dir.mktmpdir do |directory|
      files.each { |name, content| File.write(File.join(directory, name), content) }
      sources = files.keys.grep(/\.cpp\z/).map { File.join(directory, it) }
      program = File.join(directory, "program")
      messages, status = Open3.capture2e("g++", "-O2", "-flto", "-o", program, *sources)
      status.success? ? Open3.capture2e(program).first : messages
    end
  end
end
