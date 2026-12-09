class CjshDev < Formula
  desc "POSIX Shell Scripting meets Modern Shell Features."
  homepage "https://github.com/CadenFinley/cjsh"
  license "MIT"
  head "https://github.com/CadenFinley/cjsh.git", branch: "master"

  version "HEAD"

  depends_on "cmake" => :build

  conflicts_with "cjsh", because: "both install `cjsh` binaries"

  def install
    refresh_git_tags

    git_hash = begin
      if (buildpath/".git").directory?
        Utils.safe_popen_read("git", "-C", buildpath, "rev-parse", "--short", "HEAD").strip
      elsif stable? && stable.specs[:revision]
        stable.specs[:revision][0, 7]
      else
        version.to_s
      end
    rescue
      stable? && stable.specs[:revision] ? stable.specs[:revision][0, 7] : version.to_s
    end

    git_hash = "unknown" if git_hash.nil? || git_hash.empty?
    ENV["CJSH_GIT_HASH_OVERRIDE"] = "#{git_hash}-DEV"

    args = std_cmake_args + [
      "-DCMAKE_BUILD_TYPE=Release",
      "-DCJSH_BUILD_TESTS=OFF",
      "-DBUILD_TESTING=OFF"
    ]
    system "cmake", "-S", ".", "-B", "build", *args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"

    system "#{bin}/cjsh", "--version"
  end

  def refresh_git_tags
    return unless (buildpath/".git").directory?

    # Homebrew configures HEAD clones with `remote.origin.tagOpt=--no-tags`, so
    # tags pushed after the initial clone are never fetched. cjsh derives its
    # development version from the newest tag reachable from HEAD, so without
    # this the version reports whatever tag existed when the cache was created.
    args = ["-C", buildpath, "fetch", "--tags", "--force"]
    args << "--unshallow" if (buildpath/".git/shallow").exist?
    args << "origin"
    system "git", *args
  rescue StandardError => e
    opoo "Could not refresh git tags (#{e.message}); the reported version may be stale"
  end

  def caveats
    <<~EOS
      Any non-tagged releases or commits do not have the promise of not containing non-breaking changes or working builds.
      For maximum build safety and usability, stick to tagged releases or through package manager installs of released builds.
    EOS
  end

  def uninstall
    (bin/"cjsh").unlink if (bin/"cjsh").exist?

    if File.exist?("/etc/shells") && File.read("/etc/shells").include?("#{bin}/cjsh")
      ohai "Removing #{bin}/cjsh from /etc/shells"
      system "sudo", "sed", "-i", "", "/#{bin.to_s.gsub("/", "\\/")}\\/cjsh/d", "/etc/shells"
    end

    ohai "Additional files that can be manually removed:"
    puts "  ~/.cache/cjsh/        (cache directory)"
    puts "  ~/.cjprofile          (profile file)"
    puts "  ~/.cjshrc             (rc file)"
    puts "  ~/.cjsh_logout        (logout file)"
    puts ""
    puts "If cjsh was set as your login shell, change it back with:"
    puts "  chsh -s /bin/bash  # or /bin/zsh"
  end

  test do
    version_output = shell_output("#{bin}/cjsh --version 2>&1")
    assert_match "cjsh", version_output
    assert_match(/v\d+\.\d+\.\d+/, version_output)
    assert_match "hello", shell_output("#{bin}/cjsh -c 'echo hello'")
  end
end
