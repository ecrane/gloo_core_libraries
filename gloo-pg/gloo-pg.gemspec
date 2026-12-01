
lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

# Read the version from the VERSION file
version = File.read(File.expand_path("lib/VERSION", __dir__)).strip

Gem::Specification.new do |spec|
  spec.name          = 'gloo-pg'
  spec.version       = version
  spec.authors       = ['Eric Crane']
  spec.email         = ['eric.crane@mac.com']

  spec.summary       = %q{Gloo core library. PostgreSQL support.}
  spec.description   = %q{Adds PostgreSQL support to Gloo.}
  spec.homepage      = "https://github.com/ecrane/gloo"
  spec.license       = 'MIT'

  spec.metadata["gloo.type"] = "core-library"
  spec.metadata["documentation_uri"] = "https://github.com/ecrane/gloo"

  spec.files = [
    "README.md",
    "lib/gloo-pg.rb",
    "lib/pg_obj.rb"
  ]

  spec.require_paths = ['lib']

  #
  # Database specific dependencies
  #
  spec.add_dependency 'pg', '~> 1.5', '>= 1.5.3'

  #
  # Uses gloo 7.0 error handling, and gloo-db's shared driver code
  # (DbConnection) and QueryResult
  #
  spec.add_dependency 'gloo', '>= 7.0'
  spec.add_dependency 'gloo-db', '>= 1.3'

  #
  # Development Dependencies
  #
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'minitest', '>= 5.14.2'
  # stub and Mock: not part of minitest since 6.0
  spec.add_development_dependency 'minitest-mock'
  spec.add_development_dependency 'rake', '~> 13.0', '>= 13.0.1'
end
