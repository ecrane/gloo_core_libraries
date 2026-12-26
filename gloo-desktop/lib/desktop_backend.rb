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
#   stop_loop        End the loop: app.loop_ending runs inside it first
#                    (the app closes its windows), then it ends. Safe to
#                    call twice, and after the loop has ended.
#   open_window( owner, title:, width:, height:, resizable:, position: )
#                    A window view for the owner ([window]), not shown
#                    yet, with the menus. position is its x and y, or
#                    nil to centre it.
#   displays         The part of each screen windows can use, the main
#                    one first: hashes of x, y, width and height.
#   set_menus( spec ) Use these menus (DesktopMenuBar#menu_spec, plus
#                    app_name) from now on. A chosen item calls the
#                    app's menu_chosen( item ); About, about_chosen;
#                    Quit, quit_chosen.
#   choose( item )   Choose a menu item, as a person would.
#   show_about( name ) A simple About box.
#   show_message( title, text )
#                    A message box with an OK button, over the front
#                    window. Returns at once.
#   ask( view, title, text, buttons ) { |answer| … }
#                    A question over the view's window. buttons: the
#                    answers and their text ({ save: 'Save', … }), the
#                    last one cancel. Returns at once; the block gets the
#                    answer when there is one. Nothing if a question is
#                    already open.
#   enable_save( save, revert )
#                    Can Save, and Revert, be chosen now? Chosen, they
#                    call the app's save_chosen and revert_chosen.
#   open_url( url )  Open a web page in the browser. True if it opened.
#
# A window view answers:
#   add_panel( parent, settings ), add_label( parent, settings ),
#   add_button( parent, settings ) { on click },
#   add_image( parent, settings ) { on click },
#   add_link( parent, settings ) { on click },
#   add_table( parent, settings, owner )
#                    Add a control to the parent (a panel's view, or
#                    nil for the window itself), with its settings (a
#                    hash: see each control's view_settings); each
#                    gives the control's view. A control's view answers
#                    update( settings ) (its settings changed while the
#                    window is open); a button's, an image's and a
#                    link's, click. A button with look :link shows as
#                    a link. A table calls its owner when a person
#                    selects a row (view_selected( index )), opens one
#                    with a double-click or Enter (view_opened( index ))
#                    or clicks a heading (view_sorted( column )), by
#                    position on screen; types in its search box
#                    (view_filtered( text )) or presses Enter there
#                    (view_filter_entered; Down does the same).
#                    It writes settings[:filter][:criteria] into the
#                    box only when the text differs, so typing doesn't
#                    echo. It doesn't report a selection
#                    it was told to make (settings[:selected]): wx
#                    fires its event for those too, so its view must
#                    ignore it.
#   add_picker( parent, settings, owner )
#                    A [picker]'s box and button. It calls owner.open_list
#                    when a person wants the list. Its view answers
#                    open_list( list, title:, window: ) (list: a
#                    DesktopPickList; window: not as a sheet), which
#                    returns at once; list_open?; and cancel_list. When a
#                    person is done it calls view_finished( values ), nil
#                    for cancelled. The window can't be used meanwhile;
#                    closing it cancels the list.
#   update( title:, modified: )
#                    The window's title changed, or whether what it
#                    shows has unsaved changes (either one, or both).
#   show             Show it. The owner hears view_shown once it's on
#                    screen.
#   to_front         Bring it to the front. The owner hears
#                    view_activated whenever it comes to the front.
#   close            Close it, as its close button does. The owner is
#                    asked may_close?; if so it hears
#                    view_closing (still there), then view_closed (gone).
#   open?            Is it open?
#   place            Where it is, while it's open: a hash of x, y, width
#                    and height (DesktopPlaces). Minimized, where it
#                    goes back to; filling the screen, nil.
#

require 'desktop_backend/wx_backend'
require 'desktop_backend/wx_views'
require 'desktop_backend/wx_picker'
require 'desktop_backend/wx_menus'
require 'desktop_backend/fake_backend'
require 'desktop_backend/fake_views'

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
