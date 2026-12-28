# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          # A return or a break that leaves a block is the number of the place that it goes to, and 0 is no jump. Each
          # function that it goes through returns at once.
          JUMP_HEADER = <<~CPP
            #pragma once
            #include <cstdint>
            namespace BareRuby {
            struct Jump {
              int32_t target;
              const bool* running;
            };
            inline Jump jump{};
            struct Running {
              bool* running;
              explicit Running(bool* variable) : running(variable) { *running = true; }
              ~Running() { *running = false; }
            };
            }
          CPP
        end
      end
    end
  end
end
