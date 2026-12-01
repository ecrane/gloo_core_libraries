
lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

# Read the version from the VERSION file
version = File.read(File.expand_path("lib/VERSION", __dir__)).strip

Gem::Specification.new do |spec|
  spec.name          = 'gloo-web'
  spec.version       = version
  spec.authors       = ['Eric Crane']
  spec.email         = ['eric.crane@mac.com']

  spec.summary       = %q{Gloo core library. Web Server and framework.}
  spec.description   = %q{Adds Web server and framework to Gloo.}
  spec.homepage      = "https://github.com/ecrane/gloo"
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 4.0'

  spec.metadata["gloo.type"] = "core-library"
  spec.metadata["documentation_uri"] = "https://github.com/ecrane/gloo"

  spec.files = [
    "README.md",
    "lib/gloo-web.rb",
    "lib/objs/element.rb",
    "lib/objs/field.rb",
    "lib/objs/form.rb",
    "lib/objs/page.rb",
    "lib/objs/partial.rb",
    "lib/objs/svr.rb",

    "lib/routing/show_routes.rb",
    "lib/routing/resource_router.rb",
    "lib/routing/router.rb",

    "lib/web_svr/asset_info.rb",
    "lib/web_svr/asset.rb",
    "lib/web_svr/config.rb",
    "lib/web_svr/embedded_renderer.rb",
    "lib/web_svr/handler.rb",
    "lib/web_svr/request_params.rb",
    "lib/web_svr/request.rb",
    "lib/web_svr/response_code.rb",
    "lib/web_svr/response.rb",
    "lib/web_svr/server.rb",
    "lib/web_svr/session.rb",
    "lib/web_svr/table_renderer.rb",
    "lib/web_svr/web_method.rb"
  ]

  spec.require_paths = ['lib']

  #
  # Uses gloo 7.0's error handling (handle_exception, warn)
  #
  spec.add_dependency 'gloo', '>= 7.0'

  #
  # Web specific dependencies
  #
  spec.add_dependency 'thin', '~> 1.8.2'

  # Used by the session cookie; Ruby 4 no longer loads it by default
  # under Bundler.
  spec.add_dependency 'base64'

  #
  # Development Dependencies
  #
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'minitest', '>= 5.14.2'
  spec.add_development_dependency 'rake', '~> 13.0', '>= 13.0.1'
end
