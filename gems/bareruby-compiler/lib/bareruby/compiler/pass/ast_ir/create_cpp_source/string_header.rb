# frozen_string_literal: true

module BareRuby
  module Compiler
    module Pass
      module ASTIR
        class CreateCppSource
          STRING_HEADER = <<~CPP
            #pragma once
            #include <cstdint>
            namespace BareRuby {
            struct String {
              const char* bytes;
              int32_t length;
            };
            }
          CPP
        end
      end
    end
  end
end
