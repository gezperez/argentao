extends RefCounted
## The mail interface (docs/SERVER.md 13.8, SV8). The server sends mail only
## through this: `send(to, subject, body)` returns whether the mail was handed
## on. This base class is "no mail service": it sends nothing and says so, and
## the server then answers a password-reset request as it always does (so a
## missing service is not visible from outside) and logs that it could not mail.
## A real one (an SMTP relay, an HTTP mail service) is a subclass the owner
## chooses; `server/fake_mailer.gd` keeps what it was given, for tests.

func send(_to: String, _subject: String, _body: String) -> bool:
	return false


func describe() -> String:
	return "no mail service"


## A Callable(level, text) for the server's log, set by the game server; a real
## mailer reports what became of a mail through it.
var log_to := Callable()


## The server's beat (a mailer with a worker thread collects its results here)
## and its end (the worker is joined). Nothing to do for this base class.
func poll() -> void:
	pass


func shutdown() -> void:
	pass
