# frozen_string_literal: true

require "yaml"

module BareRuby
  class TargetFile
    PATH = "config/target.yml"
    NAME_PATTERN = /\A[a-z0-9][a-z0-9_-]*\z/

    def initialize(root)
      @root = root
    end

    def read
      load_document["targets"]
    end

    def write(targets)
      check_names(targets.map { |target| target["name"] })
      File.write(File.join(@root, PATH), YAML.dump(load_document.merge("targets" => targets)))
    end

    private

    def check_names(names)
      names.each do |name|
        next if name in NAME_PATTERN

        raise Error, <<~TEXT.chomp
          the target name #{name.inspect} cannot be used.
          Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        TEXT
      end
      duplicate = names.find { |name| names.count(name) > 1 }
      raise Error, "the target name #{duplicate} is already used.\nUse a different name for each target." if duplicate
    end

    def load_document
      YAML.safe_load_file(File.join(@root, PATH))
    end
  end
end
