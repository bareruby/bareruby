# frozen_string_literal: true

require "expect"
require "io/console"
require "pty"

module PseudoTerminal
  CTRL_C = "\x03"
  CTRL_D = "\x04"

  # Runs a command as Open3.capture2e does, with a pseudo terminal in the place of the pipes.
  # PTY.spawn is not used because it starts the command before the echo of the input can be turned off.
  def self.capture2e(*command, stdin_data: "", **)
    PTY.open do |terminal, command_terminal|
      command_terminal.echo = false
      # Ctrl+D ends the input, so that a command that reads more lines than expected does not wait forever.
      terminal.write(stdin_data, CTRL_D)
      pid = Process.spawn(*command, in: command_terminal, out: command_terminal, err: command_terminal, **)
      command_terminal.close
      output = read_until_closed(terminal)
      [output.gsub("\r\n", "\n"), Process.wait2(pid).last]
    end
  end

  # Runs a command as capture2e does, and presses Ctrl+C when the command has printed the question.
  # PTY.spawn is used because Ctrl+C sends SIGINT only to processes whose controlling terminal is the pseudo terminal.
  def self.capture2e_with_interrupt(*command, question:, stdin_data: "", **)
    command_output, command_input, pid = PTY.spawn(*command, **)
    command_input.echo = false
    command_input.write(stdin_data)
    output = command_output.expect(question, 10).first
    command_input.write(CTRL_C)
    output << read_until_closed(command_output)
    [output.gsub("\r\n", "\n"), Process.wait2(pid).last]
  ensure
    command_output.close
    command_input.close
  end

  def self.read_until_closed(terminal)
    output = +""
    loop { output << terminal.readpartial(4096) }
  rescue EOFError, Errno::EIO
    # Linux reports the end of the output of a pseudo terminal as Errno::EIO.
    output
  end
end
