$ErrorActionPreference = "Stop"
$Root = Join-Path $env:GITHUB_WORKSPACE "ddnet-source"
$NL = [string][char]10
$TAB = [string][char]9
function Read-Utf8([string]$Path) { return [IO.File]::ReadAllText($Path).Replace([string][char]13+$NL,$NL) }
function Write-Utf8([string]$Path,[string]$Text) { [IO.File]::WriteAllText($Path,$Text.Replace([string][char]13+$NL,$NL),[Text.UTF8Encoding]::new($false)) }
function Replace-Once([string]$Text,[string]$Old,[string]$New,[string]$Label) {
  $i=$Text.IndexOf($Old,[StringComparison]::Ordinal)
  if($i -lt 0 -or $Text.IndexOf($Old,$i+$Old.Length,[StringComparison]::Ordinal) -ge 0) { throw "Expected exactly one occurrence of '$Label'." }
  return $Text.Remove($i,$Old.Length).Insert($i,$New)
}
$ComponentDir=Join-Path $Root "src/game/client/components/tclient"
New-Item -ItemType Directory -Force -Path $ComponentDir | Out-Null
$Header=@'
#ifndef GAME_CLIENT_COMPONENTS_TCLIENT_MEDIA_WIDGET_H
#define GAME_CLIENT_COMPONENTS_TCLIENT_MEDIA_WIDGET_H
#include <game/client/component.h>
#include <engine/console.h>
#include <atomic>
#include <mutex>
#include <string>
#include <thread>
class CMediaWidget : public CComponent
{
	std::atomic<bool> m_Running{false};
	std::atomic<int> m_Command{0};
	std::thread m_Worker;
	mutable std::mutex m_Mutex;
	std::string m_Title;
	std::string m_Artist;
	bool m_Playing = false;
	bool m_HasSession = false;
#if defined(CONF_FAMILY_WINDOWS)
	void Worker();
#endif
	static void ConPrevious(IConsole::IResult *pResult, void *pUserData);
	static void ConToggle(IConsole::IResult *pResult, void *pUserData);
	static void ConNext(IConsole::IResult *pResult, void *pUserData);
public:
	int Sizeof() const override { return sizeof(*this); }
	void OnConsoleInit() override;
	void OnInit() override;
	void OnShutdown() override;
	void OnRender() override;
};
#endif
'@
$Source=@'
#include "media_widget.h"
#include <engine/graphics.h>
#include <engine/textrender.h>
#include <game/client/gameclient.h>
#include <chrono>
#if defined(CONF_FAMILY_WINDOWS)
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.h>
#include <winrt/Windows.Media.Control.h>
#pragma comment(lib, "windowsapp.lib")
#endif
void CMediaWidget::ConPrevious(IConsole::IResult *, void *pUserData) { static_cast<CMediaWidget *>(pUserData)->m_Command.store(1); }
void CMediaWidget::ConToggle(IConsole::IResult *, void *pUserData) { static_cast<CMediaWidget *>(pUserData)->m_Command.store(2); }
void CMediaWidget::ConNext(IConsole::IResult *, void *pUserData) { static_cast<CMediaWidget *>(pUserData)->m_Command.store(3); }
void CMediaWidget::OnConsoleInit()
{
	Console()->Register("media_prev", "", CFGFLAG_CLIENT, ConPrevious, this, "Play previous system media track");
	Console()->Register("media_toggle", "", CFGFLAG_CLIENT, ConToggle, this, "Toggle system media playback");
	Console()->Register("media_next", "", CFGFLAG_CLIENT, ConNext, this, "Play next system media track");
}
void CMediaWidget::OnInit()
{
#if defined(CONF_FAMILY_WINDOWS)
	if(!m_Running.exchange(true))
		m_Worker = std::thread(&CMediaWidget::Worker, this);
#endif
}
void CMediaWidget::OnShutdown()
{
	m_Running.store(false);
	if(m_Worker.joinable())
		m_Worker.join();
}
#if defined(CONF_FAMILY_WINDOWS)
void CMediaWidget::Worker()
{
	try
	{
		winrt::init_apartment(winrt::apartment_type::multi_threaded);
		auto Manager = winrt::Windows::Media::Control::GlobalSystemMediaTransportControlsSessionManager::RequestAsync().get();
		while(m_Running.load())
		{
			try
			{
				auto Session = Manager.GetCurrentSession();
				if(Session)
				{
					auto Properties = Session.TryGetMediaPropertiesAsync().get();
					auto Playback = Session.GetPlaybackInfo();
					{
						std::lock_guard<std::mutex> Lock(m_Mutex);
						m_Title = winrt::to_string(Properties.Title());
						m_Artist = winrt::to_string(Properties.Artist());
						m_Playing = Playback.PlaybackStatus() == winrt::Windows::Media::Control::GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing;
						m_HasSession = !m_Title.empty() || !m_Artist.empty();
					}
					const int Command = m_Command.exchange(0);
					if(Command == 1) Session.TrySkipPreviousAsync().get();
					else if(Command == 2) Session.TryTogglePlayPauseAsync().get();
					else if(Command == 3) Session.TrySkipNextAsync().get();
				}
				else
				{
					std::lock_guard<std::mutex> Lock(m_Mutex);
					m_Title.clear(); m_Artist.clear(); m_HasSession = false; m_Playing = false;
					m_Command.store(0);
				}
			}
			catch(const winrt::hresult_error &)
			{
				std::lock_guard<std::mutex> Lock(m_Mutex);
				m_HasSession = false;
			}
			std::this_thread::sleep_for(std::chrono::milliseconds(750));
		}
		winrt::uninit_apartment();
	}
	catch(const winrt::hresult_error &)
	{
		m_Running.store(false);
	}
}
#endif
void CMediaWidget::OnRender()
{
#if defined(CONF_FAMILY_WINDOWS)
	std::string Title, Artist;
	bool Playing, HasSession;
	{
		std::lock_guard<std::mutex> Lock(m_Mutex);
		Title = m_Title; Artist = m_Artist; Playing = m_Playing; HasSession = m_HasSession;
	}
	if(!HasSession)
		return;
	const float Width = 300.0f * Graphics()->ScreenAspect();
	Graphics()->MapScreen({0.0f, 0.0f, Width, 300.0f});
	const float BoxWidth = 116.0f;
	const float BoxHeight = 24.0f;
	const float X = (Width - BoxWidth) / 2.0f;
	const float Y = 5.0f;
	Graphics()->DrawRect(X, Y, BoxWidth, BoxHeight, ColorRGBA(0.035f, 0.045f, 0.065f, 0.88f), 3.0f, IGraphics::CORNER_ALL);
	TextRender()->TextColor(ColorRGBA(0.94f, 0.96f, 1.0f, 1.0f));
	const std::string Track = Title.empty() ? "Unknown track" : Title;
	const std::string By = Artist.empty() ? "Unknown artist" : Artist;
	TextRender()->Text(X + 4.0f, Y + 3.0f, 5.0f, Track.c_str(), BoxWidth - 8.0f);
	TextRender()->TextColor(ColorRGBA(0.60f, 0.68f, 0.78f, 1.0f));
	TextRender()->Text(X + 4.0f, Y + 11.0f, 4.0f, By.c_str(), BoxWidth - 8.0f);
	TextRender()->TextColor(ColorRGBA(0.35f, 0.86f, 0.95f, 1.0f));
	const char *pState = Playing ? "media_prev  [pause]  media_next" : "media_prev  [play]  media_next";
	TextRender()->Text(X + 4.0f, Y + 18.0f, 3.5f, pState, BoxWidth - 8.0f);
	TextRender()->TextColor(ColorRGBA(1.0f, 1.0f, 1.0f, 1.0f));
#endif
}
'@
$HeaderPath=Join-Path $ComponentDir "media_widget.h"
$StatusBarPath=Join-Path $ComponentDir "statusbar.cpp"
if(Test-Path $HeaderPath) { throw "Media widget header already exists; refusing to overwrite." }
Write-Utf8 $HeaderPath $Header
$StatusBar=Read-Utf8 $StatusBarPath
if($StatusBar.Contains("CMediaWidget::OnRender")) { throw "Media widget implementation is already present in statusbar.cpp." }
Write-Utf8 $StatusBarPath ($StatusBar+$NL+$Source)
$GameHeaderPath=Join-Path $Root "src/game/client/gameclient.h"
$GameHeader=Read-Utf8 $GameHeaderPath
$GameHeader=Replace-Once $GameHeader '#include "components/tclient/statusbar.h"' ('#include "components/tclient/statusbar.h"'+$NL+'#include "components/tclient/media_widget.h"') "media widget include"
$GameHeader=Replace-Once $GameHeader ($TAB+'CStatusBar m_StatusBar;') ($TAB+'CStatusBar m_StatusBar;'+$NL+$TAB+'CMediaWidget m_MediaWidget;') "media widget member"
Write-Utf8 $GameHeaderPath $GameHeader
$GameCppPath=Join-Path $Root "src/game/client/gameclient.cpp"
$GameCpp=Read-Utf8 $GameCppPath
$GameCpp=Replace-Once $GameCpp '&m_StatusBar, // TClient' ('&m_StatusBar, // TClient'+$NL+$TAB+$TAB+'&m_MediaWidget, // system media HUD') "media widget registration"
Write-Utf8 $GameCppPath $GameCpp
Write-Host "Added Windows SMTC metadata polling and media_prev/media_toggle/media_next commands."
