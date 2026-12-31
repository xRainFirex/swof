extends Node
## Screen navigation. Main registers itself as `main`; screens are built in code.

var main: Node
## What's showing, so it can be laid out again (a browser window reshaped).
var current := ""
var current_params := {}


func goto(screen: String, params: Dictionary = {}) -> void:
	var s: Screen
	match screen:
		"menu":
			s = MainMenuScreen.new()
		"club_select":
			s = ClubSelectScreen.new()
		"hub":
			s = HubScreen.new()
		"squad":
			s = SquadScreen.new()
		"post_match":
			s = PostMatchScreen.new()
		"tables":
			s = LeagueTableScreen.new()
		"fixtures":
			s = FixturesScreen.new()
		"day":
			s = DayScreen.new()
		"review":
			s = SeasonReviewScreen.new()
		"clubs":
			s = ClubSelectScreen.new()
			params = params.duplicate()
			params["mode"] = "view"
		"countries", "world":
			s = CountrySelectScreen.new()
			if screen == "world" and not params.has("mode"):
				params = params.duplicate()
				params["mode"] = "world"
		"coeffs":
			s = CoefficientsScreen.new()
		"settings":
			s = SettingsScreen.new()
		"jobs":
			s = JobsScreen.new()
		"loading":
			s = LoadingScreen.new()
		"transfers":
			s = TransfersScreen.new()
		"bid":
			s = BidScreen.new()
		"team":
			s = TeamScreen.new()
		"player":
			s = PlayerProfileScreen.new()
		"manager":
			s = ManagerSetupScreen.new()
		"record":
			s = ManagementRecordScreen.new()
		"finances":
			s = FinancesScreen.new()
		"saves":
			s = SavesScreen.new()
		"feedback":
			s = FeedbackScreen.new()
		"cloud":
			s = CloudScreen.new()
		"packs":
			s = PacksScreen.new()
		"nation":
			s = NationScreen.new()
		"callups":
			s = CallUpsScreen.new()
		_:
			push_error("Unknown screen: " + screen)
			return
	s.params = params
	current = screen
	current_params = params
	main.show_screen(s)
