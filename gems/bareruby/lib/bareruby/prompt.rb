# frozen_string_literal: true

module BareRuby
  class Prompt
    def terminal?
      $stdin.tty? && $stdout.tty?
    end

    def choose(question, choices)
      values = choices.each.with_index(1).to_h { |(_, value), number| [number.to_s, value] }
      loop do
        $stdout.puts question
        choices.each.with_index(1) { |(text, _), number| $stdout.puts "  #{number}. #{text}" }
        $stdout.print "Enter a number: "
        answer = $stdin.gets.strip
        return values[answer] if values.key?(answer)
      end
    end
  end
end
