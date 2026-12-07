# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The desktop backend: the seam between gloo-desktop's objects and the
# toolkit that draws them (Design Q4). The gloo objects never call the
# toolkit; they call a backend, and only the backend knows the toolkit.
# Names here are toolkit-neutral, so another toolkit means another
# backend, not renamed callers.
#
# Two backends sit behind it:
#   WxBackend    wxRuby3: real windows, wx's main loop.
#   FakeBackend  No screen. Its loop doesn't block: start returns with
#                the app still running, so a gloo test can drive it
#                (Design Q10).
#
# Every backend answers:
#   available?       Can it run here? If not, unavailable_reason says
#                    why.
#   blocks?          Does run_loop return only when the loop ends?
#   loop_ran?        Has its loop already run in this process? (wx's
#                    loop can run only once.)
#   running?         Is its loop running now?
#   run_loop( app )  Run the loop. Calls app.loop_started inside it,
#                    and (when the loop has a heartbeat) app.beat about
#                    every HEARTBEAT_MS.
#   stop_loop        End the loop. Safe to call twice, and after the
#                    loop has ended.
#
# The objects of later slices (windows, controls) add to this.
#

require 'desktop_backend/wx_backend'
require 'desktop_backend/fake_backend'

module DesktopBackend

  # Which backend: the real one, or the fake one with no screen.
  WX = :wx
  FAKE = :fake

  # How often the loop beats: runs timers and queued work, reads the
  # debugging prompt and notices Ctrl-C.
  HEARTBEAT_MS = 100

  #
  # The backend to use. In Test mode it's the fake one, so gloo tests
  # run with no screen; otherwise wx. A unit test can choose with
  # use( kind ).
  #
  def self.kind( engine )
    return @kind if @kind
    return FAKE if engine.mode == Gloo::App::Mode::TEST

    return WX
  end

  #
  # Choose the backend (WX or FAKE), or nil to go back to choosing by
  # mode. For unit tests.
  #
  def self.use( kind )
    @kind = kind
  end

  #
  # Make a backend for the engine.
  #
  def self.create( engine )
    return FakeBackend.new( engine ) if kind( engine ) == FAKE

    return WxBackend.new( engine )
  end

end
