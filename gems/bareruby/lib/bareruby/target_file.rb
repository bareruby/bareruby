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
      targets = load_document["targets"]
      # When a user deletes every target by hand, the value of targets can be empty instead of [].
      names = [*targets].map { |target| target["name"] }
      check_names_in_file(names)
      check_duplicates_in_file(names)
      targets
    end

    def write(targets)
      check_names(targets.map { |target| target["name"] })
      File.write(File.join(@root, PATH), YAML.dump(load_document.merge("targets" => targets)))
    end

    private

    def check_names_in_file(names)
      names.each do |name|
        next if name in NAME_PATTERN

        raise Error, <<~TEXT.chomp
          the target name #{name.inspect} in #{PATH} cannot be used.
          Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
          Fix the name in #{PATH}.
        TEXT
      end
    end

    def check_duplicates_in_file(names)
      duplicate = names.find { |name| names.count(name) > 1 }
      raise Error, <<~TEXT.chomp if duplicate
        the target name #{duplicate} is used by more than one target in #{PATH}.
        Use a different name for each target, and fix the names in #{PATH}.
      TEXT
    end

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
    rescue Errno::ENOENT
      raise Error, "#{PATH} was not found in #{@root}"
    rescue Psych::AliasesNotEnabled
      raise Error, <<~TEXT.chomp
        #{PATH} contains a YAML alias, which bareruby does not read.
        Write the value itself in the place of each alias.
      TEXT
    rescue Psych::Exception => e
      raise Error, "#{PATH} cannot be read: #{e.message}"
    end
  end
end
