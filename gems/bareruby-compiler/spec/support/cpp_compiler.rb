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
end
