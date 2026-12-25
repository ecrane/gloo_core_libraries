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

  #
  # Run the block, and give the message of the first error reported in
  # it, or nil if there was none. (Lines after a failed one run, so the
  # first is usually the cause.) An exception has no message here:
  # SEE_LOG says where it is.
  #
  def first_error
    messages = []
    before = @engine.run_error_count
    error = @engine.heap.error
    error.extend( DesktopErrorWatch )
    error.watchers << messages
    yield
    return nil if @engine.run_error_count == before

    return messages.first || DesktopDocument::SEE_LOG
  ensure
    # By identity: two watchers can hold the same messages.
    error&.watchers&.delete_if { |w| w.equal?( messages ) }
  end

end

#
# Added to gloo's error object, to note each error as it's reported:
# its value is cleared by the next line that works.
#
module DesktopErrorWatch

  #
  # The lists to add each message to.
  #
  def watchers
    return @watchers ||= []
  end

  #
  # An error was reported.
  #
  def set_to( new_value, *rest )
    watchers.each { |w| w << new_value.to_s }
    super
  end

end
