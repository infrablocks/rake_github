# frozen_string_literal: true

require 'spec_helper'

describe RakeGithub::TaskSets::Workflows do
  include_context 'rake'

  def with_environment(variables)
    previous = variables.keys.to_h { |name| [name, ENV.fetch(name, nil)] }
    variables.each { |name, value| ENV[name] = value }
    yield
  ensure
    previous.each { |name, value| ENV[name] = value }
  end

  it 'adds the lint task and the tasks which fetch arbitre' do
    described_class.define

    expect(Rake.application)
      .to(have_tasks_defined(
            %w[workflows:lint
               workflows:arbitre:clean
               workflows:arbitre:download
               workflows:arbitre:extract
               workflows:arbitre:fetch
               workflows:arbitre:ensure]
          ))
  end

  it 'nests the tasks in the namespace when one is given' do
    described_class.define(namespace: :github)

    expect(Rake.application)
      .to(have_tasks_defined(
            %w[github:workflows:lint github:workflows:arbitre:ensure]
          ))
  end

  it 'fetches arbitre 3.0.0 by default' do
    described_class.define

    expect(Rake::Task['workflows:arbitre:ensure'].creator.version)
      .to(eq('3.0.0'))
  end

  it 'uses the given version of arbitre' do
    described_class.define(version: '3.1.0')

    expect(Rake::Task['workflows:arbitre:ensure'].creator.version)
      .to(eq('3.1.0'))
  end

  it 'keeps arbitre in the cache of the user, outside the repository' do
    with_environment('XDG_CACHE_HOME' => nil, 'HOME' => '/home/some-user') do
      described_class.define
    end

    expect(Rake::Task['workflows:arbitre:ensure'].creator.path)
      .to(eq('/home/some-user/.cache/rake_github/arbitre/3.0.0'))
  end

  it 'honours XDG_CACHE_HOME' do
    with_environment('XDG_CACHE_HOME' => '/var/cache') do
      described_class.define
    end

    expect(Rake::Task['workflows:arbitre:ensure'].creator.path)
      .to(eq('/var/cache/rake_github/arbitre/3.0.0'))
  end

  it 'uses the given path' do
    described_class.define(path: 'vendor/arbitre')

    expect(Rake::Task['workflows:arbitre:ensure'].creator.path)
      .to(eq('vendor/arbitre'))
  end

  it 'downloads the release of arbitre for the platform' do
    described_class.define

    download = Rake::Task['workflows:arbitre:download'].creator

    expect([download.uri_template, download.file_name_template, download.type])
      .to(eq(['https://github.com/jdx/arbitre/releases/download/' \
              'v<%= @version %>/arbitre_<%= @version %>_' \
              '<%= @platform_os_name %>_<%= @platform_cpu_name %><%= @ext %>',
              'arbitre<%= @ext %>',
              :tar_gz]))
  end

  it 'lints with the arbitre it fetched' do
    described_class.define(path: 'vendor/arbitre')

    expect(Rake::Task['workflows:lint'].creator.binary)
      .to(eq('vendor/arbitre/bin/arbitre'))
  end

  it 'lints the given directory' do
    described_class.define(directory: 'some/repository')

    expect(Rake::Task['workflows:lint'].creator.directory)
      .to(eq('some/repository'))
  end

  it 'fetches arbitre only when it is not there yet' do
    Dir.mktmpdir do |path|
      described_class.define(path:)
      needs_fetch = Rake::Task['workflows:arbitre:ensure'].creator.needs_fetch
      before = needs_fetch.call(nil)
      FileUtils.mkdir_p(File.join(path, 'bin'))
      FileUtils.touch(File.join(path, 'bin', 'arbitre'))

      expect([before, needs_fetch.call(nil)]).to(eq([true, false]))
    end
  end
end
