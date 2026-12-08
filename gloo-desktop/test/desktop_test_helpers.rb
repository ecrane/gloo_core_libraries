# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What the window and control tests share: the fake backend, and
# loading an app (the test class's APP, or other gloo source) and
# starting its desktop.
#
require 'tmpdir'

module DesktopTestHelpers

  def setup
    super
    DesktopBackend.use( DesktopBackend::FAKE )
  end

  def teardown
    DesktopBackend.use( nil )
    super
  end

  #
  # Run a gloo command.
  #
  def run_cmd( cmd )
    @engine.parser.parse_immediate( cmd ).run
  end

  #
  # Load gloo source, as if from a file.
  #
  def load_gloo( source = self.class::APP )
    Dir.mktmpdir do |dir|
      path = File.join( dir, 'app.gloo' )
      File.write( path, source )
      run_cmd "load #{path}"
    end
  end

  #
  # Load the app and start the desktop.
  #
  def start_app( source = self.class::APP )
    load_gloo source
    run_cmd 'tell d to start'
  end

  #
  # Find an object by path.
  #
  def obj( path )
    return Gloo::Core::Pn.new( @engine, path ).resolve
  end

end
