require 'fileutils'
require 'minitest/autorun'
require 'tmpdir'
require 'puppet-deptool/environment'

class EnvironmentTest < Minitest::Test
  class LocalEnvironment < PuppetDeptool::Environment
    attr_reader :cloned

    def initialize(path)
      @control_repo = Struct.new(:prefix, :path).new('test', path)
      @cloned = []
    end

    def clone_or_update(repo)
      @cloned << repo['name']
      cache = File.join(File.dirname(path), repo['name'])
      Dir.mkdir(cache)
      cache
    end

    def checkout(branch, opts)
    end
  end

  def setup
    @root = Dir.mktmpdir
    @control = File.join(@root, 'control')
    Dir.mkdir(@control)
    @environment = LocalEnvironment.new(@control)
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def prepare_links(*names)
    links = names.map { |name| { 'link_name' => name, 'r10k_source' => 'data' } }
    util = PuppetDeptool::Util
    util.stub(:r10k_control_repos, { 'test' => {} }) do
      util.stub(:envlink_config, { 'links' => { 'test' => links } }) do
        util.stub(:r10k_config, { 'sources' => { 'data' => {} } }) do
          util.stub(:envlink_branch, 'main') { @environment.prepare_envlink_targets }
        end
      end
    end
  end

  def test_existing_fixture_is_preserved_and_later_links_are_created
    fixture = File.join(@control, 'shared_hieradata')
    Dir.mkdir(fixture)
    File.write(File.join(fixture, 'data.yaml'), 'fixture')
    prepare_links('shared_hieradata', 'modules')

    refute File.symlink?(fixture)
    assert_equal 'fixture', File.read(File.join(fixture, 'data.yaml'))
    assert_equal ['modules'], @environment.cloned
    assert_equal File.join(@root, 'modules'), File.readlink(File.join(@control, 'modules'))
  end

  def test_existing_symlinks_are_updated
    File.symlink(@root, File.join(@control, 'data'))
    File.symlink(File.join(@root, 'missing'), File.join(@control, 'modules'))
    prepare_links('data', 'modules')

    %w[data modules].each do |name|
      assert_equal File.join(@root, name), File.readlink(File.join(@control, name))
    end
  end
end
