# frozen_string_literal: true

module BareRuby
  module Compiler
    module ASTIR
      class BareRubyAST
        module NodeFields
          module ClassMethods
            def sub_code_blocks(*names)
              names.each { define_sub_code_block(it) }
              nil
            end

            def value(name, keyword: true, writer: false, default: nil)
              field_names << name
              keyword_names << name if keyword
              defaults[name] = default unless keyword
              writer || !keyword ? attr_accessor(name) : attr_reader(name)
              nil
            end

            def reference(name, keyword: true, writer: false, default: nil)
              reference_names << name
              value(name, keyword:, writer:, default:)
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
          end
        end
      end
    end
  end
end
