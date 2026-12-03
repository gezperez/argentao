extends "res://server/mailer.gd"
## A mailer that sends nothing and keeps every mail in `sent`, for tests and
## for trying the reset flow by hand.

var sent: Array = []
var fail := false


func send(to: String, subject: String, body: String) -> bool:
	if fail:
		return false
	sent.append({"to": to, "subject": subject, "body": body})
	return true


func describe() -> String:
	return "fake mailer"


## The reset code in the last mail ("" if none): the text after "code: ".
func last_code() -> String:
	if sent.is_empty():
		return ""
	var body: String = str(sent[-1]["body"])
	var at: int = body.find("code: ")
	return body.substr(at + 6, 14).strip_edges() if at >= 0 else ""
