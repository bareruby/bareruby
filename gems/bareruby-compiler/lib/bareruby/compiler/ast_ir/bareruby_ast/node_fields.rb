# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        module NodeFields
          module ClassMethods
            def sub_code_blocks(*names)
              names.each { define_sub_code_block(it) }
              define_field_methods
            end

            def value(name, keyword: true, writer: false, default: nil)
              field_names << name
              keyword_names << name if keyword
              defaults[name] = default unless keyword
              writer || !keyword ? attr_accessor(name) : attr_reader(name)
              define_field_methods
            end

            def reference(name, keyword: true, writer: false, default: nil)
              reference_names << name
              value(name, keyword:, writer:, default:)
            end

            def kind_name
              name.split("::").last.delete_suffix("Node").gsub(/(?<=.)(?=[A-Z])/, "_").downcase
            end

            def field_names = @field_names ||= []
            def reference_names = @reference_names ||= []
            def keyword_names = @keyword_names ||= []
            def sub_code_block_names = @sub_code_block_names ||= []
            def defaults = @defaults ||= {}

            private

            def define_sub_code_block(name)
              sub_code_block_names << name
              class_eval(<<~RUBY, __FILE__, __LINE__ + 1)
                # def receiver = @sub_code_blocks[:receiver]
                def #{name} = @sub_code_blocks[:#{name}]
              RUBY
            end

            # The names are written into the code because the passes make and match so many nodes that a lookup of each
            # field by its name would slow the compiler. Each declaration defines the methods again, and an alias of a
            # method to itself keeps Ruby from warning about that.
            def define_field_methods
              alias_method(:deconstruct_keys, :deconstruct_keys)
              alias_method(:initialize_fields, :initialize_fields)
              define_deconstruct_keys
              define_initialize_fields
              nil
            end

            def define_deconstruct_keys
              entries = [:span, *field_names, *sub_code_block_names].map { "#{it}:" }
              class_eval(<<~RUBY, __FILE__, __LINE__ + 1)
                # def deconstruct_keys(_keys) = { span:, name:, type:, receiver: }
                def deconstruct_keys(_keys) = { #{entries.join(", ")} }
              RUBY
            end

            # Without **nil, Ruby would report an unknown keyword as a positional argument in a class without a keyword.
            def define_initialize_fields
              keywords = keyword_names.empty? ? "**nil" : keyword_names.map { "#{it}:" }.join(", ")
              terminal_nodes = sub_code_block_names.map { "#{it}: SubCodeBlockTerminalNode.new(self, :#{it})" }
              class_eval(<<~RUBY, __FILE__, __LINE__ + 1)
                # private def initialize_fields(name:)
                #   @name = name; @type = nil
                #   @sub_code_blocks = { receiver: SubCodeBlockTerminalNode.new(self, :receiver) }
                #   nil
                # end
                private def initialize_fields(#{keywords})
                  #{field_assignments.join("; ")}
                  @sub_code_blocks = { #{terminal_nodes.join(", ")} }
                  nil
                end
              RUBY
            end

            def field_assignments
              given = keyword_names.map { "@#{it} = #{it}" }
              given + defaults.map { |name, value| "@#{name} = #{value.inspect}" }
            end
          end

          def deconstruct_keys(_keys) = { span: }

          def redirect_references(copies)
            self.class.reference_names.each do |name|
              value = public_send(name)
              redirected = value.is_a?(Array) ? value.map { copies.fetch(it, it) } : copies.fetch(value, value)
              instance_variable_set(:"@#{name}", redirected)
            end
            nil
          end

          # A class whose nodes the program can run declares the field, and no program runs a node of the others.
          def completes = nil

          def references = self.class.reference_names.flat_map { public_send(it) }.compact

          # The default inspect would follow the parent, the nodes beside it and the sub code blocks to the whole tree.
          def inspect
            "#<#{self.class.to_s.delete_prefix("BareRuby::Compiler::ASTIR::")}#{" line #{span.start_line}" if span}>"
          end

          private

          def initialize_fields(**nil)
            @sub_code_blocks = {}
            nil
          end
        end
      end
    end
  end
end
