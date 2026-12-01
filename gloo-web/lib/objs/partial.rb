# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2024 Eric Crane.  All rights reserved.
#
# A partial page.
#

module Objs
  class Partial < Gloo::Core::Obj

    KEYWORD = 'partial'.freeze
    KEYWORD_SHORT = 'part'.freeze

    # Events
    ON_RENDER = 'on_render'.freeze
    AFTER_RENDER = 'after_render'.freeze

    # Parameters used during render.
    PARAMS = 'params'.freeze

    # Content
    CONTENT = 'content'.freeze


    #
    # The name of the object type.
    #
    def self.typename
      return KEYWORD
    end

    #
    # The short name of the object type.
    #
    def self.short_typename
      return KEYWORD_SHORT
    end

    #
    # Set the value with any necessary type conversions.
    #
    def set_value( new_value )
      self.value = new_value.to_s
    end

    #
    # Does this object support multi-line values?
    # Initially only true for scripts.
    #
    def multiline_value?
      return false
    end

    #
    # Get the content obj.
    #
    def content
      return find_child CONTENT
    end

    #
    # Get the params hash from the child object.
    # Returns nil if there is none.
    #
    def params_hash
      params_can = find_child PARAMS
      return nil unless params_can

      h = {}
      params_can.children.each do |o|
        h[ o.name ] = o.value
      end

      return h
    end


    # ---------------------------------------------------------------------
    #    Events
    # ---------------------------------------------------------------------

    #
    # Run the on render script if there is one.
    #
    def run_on_render
      o = find_child ON_RENDER
      return unless o

      Gloo::Exec::Dispatch.message( @engine, 'run', o )
    end

    #
    # Run the on rendered script if there is one.
    #
    def run_after_render
      o = find_child AFTER_RENDER
      return unless o

      Gloo::Exec::Dispatch.message( @engine, 'run', o )
    end


    # ---------------------------------------------------------------------
    #    Children
    # ---------------------------------------------------------------------

    #
    # Does this object have children to add when an object
    # is created in interactive mode?
    # This does not apply during obj load, etc.
    #
    def add_children_on_create?
      return true
    end

    #
    # Add children to this object.
    # This is used by containers to add children needed
    # for default configurations.
    #
    def add_default_children
      fac = @engine.factory

      fac.create_script ON_RENDER, '', self
      fac.create_script AFTER_RENDER, '', self

      fac.create_can PARAMS, self
      fac.create_can CONTENT, self
    end


    # ---------------------------------------------------------------------
    #    Messages
    # ---------------------------------------------------------------------

    #
    # Get a list of message names that this object receives.
    #
    def self.messages
      return super + [ 'render' ]
    end

    #
    # Render the partial and put the HTML in it, or false if it can't
    # render. Only works inside a running web app.
    #
    def msg_render
      return nil unless Page.can_render?( @engine, self )

      part_content = self.render
      @engine.heap.it.set_to( part_content.nil? ? false : part_content )
      return part_content
    end


    # ---------------------------------------------------------------------
    #    Render
    # ---------------------------------------------------------------------

    # 
    # Render the page.
    # Use the specified render function or HTML by default.
    # 
    def render( render_ƒ = :render_html )
      run_on_render

      part_content = +''  # +'' : a string that can be added to
      data = content
      if data.children.empty?
        part_content = data.value
      else
        data.children.each do |e|
          part_content << e.send( render_ƒ )
        end
      end
    
      # part_content = Page.render_params part_content, params_hash
      part_content = @engine.running_app.obj.embedded_renderer.render part_content, params_hash

      run_after_render
      return part_content
    end

    # 
    # Render the layout with the body and head params.
    # 
    def render_layout( head, body )
      run_on_render

      part_content = +''  # +'' : a string that can be added to
      content.children.each do |e|
        e = Gloo::Objs::Alias.resolve_alias( @engine, e )

        obj = e.find_child CONTENT
        e = obj if obj

        part_content << Element.render_obj( e, :render_html, @engine )
      end
    
      params = params_hash || {}
      params[ 'head' ] = head
      params[ 'body' ] = body

      # part_content = Page.render_params part_content, params
      part_content = @engine.running_app.obj.embedded_renderer.render part_content, params

      run_after_render
      return part_content
    end

    # ---------------------------------------------------------------------
    #    Object Documentation
    # ---------------------------------------------------------------------

    #
    # Get the object's documentation data.
    #
    def self.doc_data
      {
        :name => KEYWORD,
        :shortcut => KEYWORD_SHORT,
        :description => 'A partial web page hosted in a gloo web ' \
          'server. By convention use an underscore prefix in the name ' \
          "of the partial — e.g. _icons.gloo — to set it apart from " \
          'pages and other gloo files.',
        :children => [
          'on_render (script) — Run when the partial page is going to be rendered.',
          'after_render (script) — Run after the partial page has been rendered.',
          'params (container) — Optional. Parameters to the partial page when rendered.',
          'content (element) — The contents of the partial page.'
        ],
        :messages => [
          'render — Manually render the content of the partial page; the HTML is put in it, or false if it can\'t render. Only works inside a running web app (it is an error otherwise). Normally the render is called by the web server when the page containing the partial is requested.'
        ],
        :examples => <<~EXAMPLES.strip
          shared [can] :
            nav [part] :
              on_render [script] :
                put ^.params.cnt + 1 into ^.params.cnt
              params [container] :
                cnt [int] : 0
              content [can] :
                div_nav [e] : BEGIN
                  <div class="mt-1 mb-3">
                    <a href="/">
                      <button type="button" class="btn btn-primary">
                      Home </button></a>
                    <%= cnt %>
                  </div>
                  END
        EXAMPLES
      }
    end

  end
end
