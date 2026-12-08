# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Running a desktop object's own scripts (on_start, on_open,
# on_click…), the same way for every object: Ctrl-C stops the script
# the gloo way, and an error is reported with its location, so the
# loop and the window carry on. Included in the object's class.
#

module DesktopScript

  #
  # Run the child script with the given name, if there is one.
  #
  def run_desktop_script( name )
    o = find_child name
    return unless o

    @engine.run_interruptible { Gloo::Exec::Dispatch.message( @engine, 'run', o ) }
  rescue StandardError, ScriptError => e
    @engine.handle_exception e
  end

end
