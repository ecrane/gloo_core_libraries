# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
require 'test_helper'
require 'stringio'

class DesktopPromptTest < BaseEngineTest

  def setup
    super
    @reader, @writer = IO.pipe
    @out = StringIO.new
    @prompt = DesktopPrompt.new( @engine, @reader, @out )
  end

  def teardown
    @reader.close unless @reader.closed?
    @writer.close unless @writer.closed?
    super
  end

  def test_show
    @prompt.show
    assert_equal DesktopPrompt::PROMPT, @out.string
  end

  def test_poll_with_nothing_typed_does_nothing
    @prompt.poll
    assert_equal '', @out.string
    assert @prompt.open?
  end

  def test_poll_runs_a_typed_line
    @writer.puts 'create x as int : 7'
    @prompt.poll
    assert_equal 7, @engine.heap.root.find_child( 'x' ).value
    assert @out.string.end_with?( DesktopPrompt::PROMPT )
  end

  def test_end_of_input_closes_the_prompt
    @writer.close
    @prompt.poll
    refute @prompt.open?
    assert_equal "\n", @out.string
  end

  def test_closed_prompt_reads_nothing
    @prompt.close
    @writer.puts 'create x as int : 7'
    @prompt.poll
    assert_nil @engine.heap.root.find_child( 'x' )
  end

end
