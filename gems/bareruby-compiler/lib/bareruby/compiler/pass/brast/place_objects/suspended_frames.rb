# frozen_string_literal: true

require_relative "../../../ast_ir/bareruby_ast"

module BareRuby
  module Compiler
    module Pass
      module BRAST
        class PlaceObjects
          # Tells whether the methods, the blocks, and the lambdas that wait while a block or a lambda runs can refer to
          # an object. The block or the lambda has no name for their variables.
          class SuspendedFrames
            def initialize(root)
              @variables = {}.compare_by_identity
              @calls = {}.compare_by_identity
              collect(root, root)
            end

            # A literal that lasts can run after the node that evaluates it, so any frame that can run it can wait for
            # it. Any other literal runs only during the call that takes it.
            def refer?(literal, lasting, frame, paths, &)
              calls = lasting ? running_calls(frame, literal) : [literal.parent]
              frames = waiting_frames(calls, literal, lasting).reject { it.equal?(frame) }
              return true if frames.flat_map { @variables.fetch(it, []) }.any? { paths.leads_from_variable?(it) }

              [*calls, *frames.flat_map { running_calls(it, literal) }].any?(&)
            end

            private

            def waiting_frames(calls, literal, lasting)
              frames = lasting ? @calls.keys : calls.flat_map { frames_from(called(it)) }
              frames.select { running_calls(it, literal).any? }
            end

            def collect(node, frame)
              add(node, frame)
              frame = node if frame?(node)
              node.sub_code_blocks.each_value do |terminal|
                child = terminal.after
                until child.terminal?
                  collect(child, frame)
                  child = child.after
                end
              end
            end

            def add(node, frame)
              (@variables[frame] ||= []) << node if node.is_a?(Compiler::ASTIR::BareRubyAST::VariableDefinitionNode)
              (@calls[frame] ||= []) << node if call?(node)
            end

            def call?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::SuperNode,
                   Compiler::ASTIR::BareRubyAST::NewInstanceNode, Compiler::ASTIR::BareRubyAST::YieldNode,
                   Compiler::ASTIR::BareRubyAST::ProcCallNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode,
                   Compiler::ASTIR::BareRubyAST::FailureNode
                true
              else false
              end
            end

            def frame?(node)
              case node
              when Compiler::ASTIR::BareRubyAST::MethodDefinitionNode, Compiler::ASTIR::BareRubyAST::BlockNode,
                   Compiler::ASTIR::BareRubyAST::LambdaNode
                true
              else false
              end
            end

            def called(call)
              case call
              when Compiler::ASTIR::BareRubyAST::YieldNode, Compiler::ASTIR::BareRubyAST::ProcCallNode
                call.callees || []
              when Compiler::ASTIR::BareRubyAST::CallNode, Compiler::ASTIR::BareRubyAST::EmbeddedStatementsNode
                [call.callee, call.nil_callee].compact
              else [call.callee].compact
              end
            end

            def frames_from(frames)
              visited = {}.compare_by_identity
              until frames.empty?
                frame, *frames = frames
                next if visited.key?(frame)

                visited[frame] = true
                frames += @calls.fetch(frame, []).flat_map { called(it) }
              end
              visited.keys
            end

            def running_calls(frame, literal)
              @calls.fetch(frame, []).select { |call| frames_from(called(call)).any? { it.equal?(literal) } }
            end
          end
        end
      end
    end
  end
end
