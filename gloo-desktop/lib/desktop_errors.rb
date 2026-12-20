# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Reporting that a desktop message couldn't be done, the same way for
# every object: the error is reported, and it is false (gloo's rule:
# when something goes wrong, it is false), so a script can tell.
# Included in the object's class.
#

module DesktopErrors

  #
  # Report the error (a runtime error: understood, but couldn't be
  # done), and set it to false. Returns false.
  #
  def failed( msg )
    @engine.err msg
    @engine.heap.it.set_to false
    return false
  end

end
