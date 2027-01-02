# frozen_string_literal: true

require "yaml"

module BareRuby
  class TargetFile
    PATH = "config/target.yml"

    def initialize(root)
      @root = root
    end

    def read
      load_document["targets"]
    end

    def write(targets)
      File.write(File.join(@root, PATH), YAML.dump(load_document.merge("targets" => targets)))
    end

    private

    def load_document
      YAML.safe_load_file(File.join(@root, PATH))
    end
  end
end
