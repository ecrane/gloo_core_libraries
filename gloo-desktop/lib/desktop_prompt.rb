# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The debugging prompt while the desktop's loop runs. The loop owns
# the main thread, so gloo's own prompt (Reline) can't read: instead
# each heartbeat checks whether a line has been typed, without waiting,
# and runs it as the gloo prompt would. Plain lines: no editing,
# history or completion. Good enough for debugging (Design Q6).
#
# Ctrl-D stops the prompt; the app keeps running.
#

class DesktopPrompt

  PROMPT = 'gloo (desktop) > '.freeze

  #
  # Set up the prompt, reading from the given input (stdin).
  #
  def initialize( engine, input = $stdin, output = $stdout )
    @engine = engine
    @input = input
    @output = output
    @open = true
  end

  #
  # Is the prompt still reading?
  #
  def open?
    return @open
  end

  #
  # Show the prompt.
  #
  def show
    @output.print PROMPT
    @output.flush
  end

  #
  # Run a typed line, if there is one; never waits for one.
  #
  def poll
    return unless @open
    return unless line_ready?

    line = @input.gets
    return close if line.nil?

    @engine.run_interruptible { @engine.process_cmd line.chomp }
    show if @open
  end

  #
  # The input has ended (Ctrl-D): stop reading, and end the line.
  #
  def close
    @open = false
    @output.puts
  end


  private

  #
  # Is there something to read now?
  #
  def line_ready?
    return IO.select( [ @input ], nil, nil, 0 ) ? true : false
  end

end
