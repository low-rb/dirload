# frozen_string_literal: true

require 'tmpdir'
require_relative '../../lib/dirload'

RSpec.describe Dirload::Unloader do
  # A directory with a class in a module that was defined before it loaded and a class of its own.
  def write_app(dir, version)
    File.write(File.join(dir, 'reloaded.rb'), <<~RUBY)
      class Reloaded
        VERSION = #{version}
        class Nested; end
      end

      ReloadedPoint = Data.define(:x)

      module Namespace
        class Reopened; def self.version = #{version}; end
        COUNT = #{version}
      end
    RUBY
  end

  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
      Dirload.unload(dir)
    end
  end

  it 'unloads the constants a directory defined so it loads again with its changes' do
    write_app(@dir, 1)
    dirload(@dir)
    write_app(@dir, 2)

    expect(Dirload.unload(@dir)).to contain_exactly('Reloaded', 'ReloadedPoint', 'Namespace::Reopened', 'Namespace::COUNT')
    expect(defined?(Reloaded)).to be_nil

    expect { dirload(@dir) }.not_to output.to_stderr
    expect(Reloaded::VERSION).to eq(2)
    expect(Namespace::Reopened.version).to eq(2)
    expect(Namespace::COUNT).to eq(2)
  end

  it 'keeps the constants that were defined before it loaded' do
    write_app(@dir, 1)
    dirload(@dir)
    Dirload.unload(@dir)

    expect(defined?(Namespace)).to eq('constant')
  end

  it 'unloads nothing from a directory it never loaded' do
    expect(Dirload.unload(@dir)).to eq([])
  end
end
