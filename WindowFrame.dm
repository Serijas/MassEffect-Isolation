// Every window of the game opens through this file, so it gets a title bar in the
// interface style (WindowFrame.html) instead of the white one of Windows. Included
// by InterfaceSettings.dm.
//   OpenWindow(page, id, title, width, height)   any page from ThemedPage()
//   AskText, AskMessage, AskNumber, AskChoice    like input(), null after Cancel
//   AskButtons                                   like alert()
// Only the choice of a file or a color still opens a window of Windows itself.

// The title bar comes on top of the height of the page, see WindowFrame.html.
#define WINDOW_BAR 32
#define MAX_ANSWER_PIECES 100

// close_link: what the X sends to Topic(). A window that is open already only gets
// the new page and stays where the player put it. alpha: 255 is solid.
/client/proc/OpenWindow(page, id, title, width, height, close_link, can_resize = 1, alpha = 255)
    // A closed window still exists, but unseen.
    var/is_open = winexists(src, id) && winget(src, id, "is-visible") == "true"
    var/frame = file2text('WindowFrame.html')
    frame = replacetext(frame, "__CLIENT_REF__", "\ref[src]")
    frame = replacetext(frame, "__WINDOW_ID__", id)
    frame = replacetext(frame, "__CAN_RESIZE__", "[can_resize]")
    frame = replacetext(frame, "__IS_NEW__", is_open ? "0" : "1")
    frame = replacetext(frame, "__WINDOW_ALPHA__", "[alpha]")
    frame = replacetext(frame, "__WINDOW_CLOSE__", close_link || "window_close=[id]")
    frame = replacetext(frame, "__WINDOW_TITLE__", html_encode(uppertext(title)))
    page = replacetext(page, "</body>", "[frame]</body>")
    // The task bar shows the title of the page.
    var/static/regex/page_title = regex(@"<title>.*?</title>")
    page = page_title.Replace(page, "<title>[html_encode(title)]</title>")
    if(is_open)
        src << browse(page, "window=[id]")
        return
    src << browse(page, "window=[id];size=[width]x[height + WINDOW_BAR];titlebar=0;can_resize=0")
    winset(src, id, list("title" = title, "titlebar" = "false", "can-resize" = "false", "on-close" = ".window-closed [id]", "alpha" = "0"))
    // Unseen, because an empty page is white. The page shows its window as soon as
    // it has its colors. If it never answers, the window appears anyway.
    spawn(30)
        if(winexists(src, id))
            winset(src, id, "alpha=[alpha]")

/client/proc/CloseWindow(id)
    if(id == "admin_players")
        players_window_open = 0
    src << browse(null, "window=[id]")

// Alt+F4. The creator and the questions have commands of their own.
/client/verb/WindowClosed(id as text)
    set name = ".window-closed"
    set hidden = 1
    switch(id)
        if("admin_players")
            players_window_open = 0
        if("interface_settings")
            interface_settings_open = 0
        if("search")
            search_tile = null
        if("window_colors")
            if(style_settings_open)
                HandleStyleAction(list("ui_style" = "close"))

// ---- Questions

/datum/question
    var/answer
    var/is_answered = 0
    var/list/pieces

/client
    // Id of the window = question.
    var/tmp/list/questions = list()

// The first button is the highlighted one, the last one also answers for the X.
/client/proc/AskButtons(message, title, list/buttons = list("OK"))
    var/number = Ask("buttons", message, title, buttons)
    if(!isnum(number) || number < 1 || number > buttons.len)
        number = buttons.len
    return buttons[round(number)]

/client/proc/AskChoice(message, title, list/choices, normal)
    var/number = Ask("choice", message, title, choices, normal)
    if(!isnum(number) || number < 1 || number > choices.len)
        return null
    return choices[round(number)]

/client/proc/AskText(message, title, normal)
    var/answer = Ask("text", message, title, null, normal)
    return istext(answer) ? answer : null

// Several lines.
/client/proc/AskMessage(message, title, normal)
    var/answer = Ask("message", message, title, null, normal)
    return istext(answer) ? answer : null

/client/proc/AskNumber(message, title, normal)
    var/answer = Ask("number", message, title, null, normal)
    return istext(answer) ? text2num(answer) : null

// Waits for the answer, just like input() does.
/client/proc/Ask(kind, message, title, list/choices, normal)
    var/list/names = list()
    for(var/choice in choices)
        names += "[choice]"
    // The first free name, because BYOND keeps every closed window in memory.
    var/number = 1
    while(questions["question[number]"])
        number++
    var/id = "question[number]"
    var/datum/question/question = new
    questions[id] = question
    var/data = json_encode(list("id" = id, "kind" = kind, "message" = message, "choices" = names, "normal" = isnull(normal) ? null : "[normal]"))
    var/page = replacetext(ThemedPage(file2text('QuestionWindow.html')), "__QUESTION__", replacetext(data, "<", "\\u003c"))
    OpenWindow(page, id, title, 480, choices && kind == "choice" ? 420 : 200, "question=[id]", 0)
    winset(src, id, list("on-close" = ".question-closed [id]"))
    while(!question.is_answered)
        sleep(1)
    questions -= id
    src << browse(null, "window=[id]")
    return question.answer

/client/proc/ReadAnswer(list/fields)
    var/id = fields["question"]
    var/datum/question/question = questions[id]
    if(!question || question.is_answered)
        return
    var/number = text2num(fields["number"])
    // The X of the window.
    if(!number)
        question.is_answered = 1
        return
    var/total = text2num(fields["total"])
    if(!isnum(total) || total > MAX_ANSWER_PIECES || number > total)
        return
    if(number == 1)
        question.pieces = list()
    if(!question.pieces || number != question.pieces.len + 1)
        return
    question.pieces += fields["data"]
    if(number < total)
        src << output("[number + 1]", "[id].browser:sendPiece")
        return
    try
        question.answer = json_decode(jointext(question.pieces, ""))
    catch
        question.answer = null
    question.is_answered = 1

// Alt+F4.
/client/verb/QuestionClosed(id as text)
    set name = ".question-closed"
    set hidden = 1
    var/datum/question/question = questions[id]
    if(question)
        question.is_answered = 1
