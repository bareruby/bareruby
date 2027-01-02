# frozen_string_literal: true

module BareRuby
  class Prompt
    def terminal?
      $stdin.tty? && $stdout.tty?
    end
  end
end
