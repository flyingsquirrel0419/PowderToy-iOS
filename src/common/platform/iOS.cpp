#include "Platform.h"

#include <cstdio>
#include <cstdlib>
#include <mach-o/dyld.h>
#include <sys/time.h>

namespace Platform
{
ByteString DefaultDdir()
{
	// iOS makes Documents writable in the app container. Keeping native saves
	// here also lets the app expose them through Files.
	if (const auto *home = std::getenv("HOME"); home && *home)
	{
		auto path = ByteString(home) + "/Documents";
		if (DirectoryExists(path) || MakeDirectory(path))
		{
			return path;
		}
	}
	return {};
}

ByteString ExecutableNameFirstApprox()
{
	ByteString path(1024, '\0');
	auto size = static_cast<uint32_t>(path.size());
	if (_NSGetExecutablePath(path.data(), &size) != 0)
	{
		path.resize(size);
		if (_NSGetExecutablePath(path.data(), &size) != 0)
		{
			return {};
		}
	}
	path.resize(std::char_traits<char>::length(path.c_str()));
	return path;
}

ByteString ExecutableName()
{
	return ExecutableNameFirstApprox();
}

long unsigned int GetTime()
{
	timeval now{};
	gettimeofday(&now, nullptr);
	return static_cast<unsigned long>(now.tv_sec) * 1000UL + static_cast<unsigned long>(now.tv_usec) / 1000UL;
}

void OpenURI(ByteString)
{
	std::fputs("External links are unavailable in this offline iOS build.\n", stderr);
}

bool CanUpdate()
{
	return false;
}

void DoRestart()
{
	std::fputs("Restart the iOS app manually.\n", stderr);
}

bool UpdateStart(std::span<const char>)
{
	return false;
}

bool UpdateFinish()
{
	return true;
}

void UpdateCleanup()
{
}

void SetupCrt()
{
}
}
