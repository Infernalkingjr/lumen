import QtQuick
import QtWebEngine

// Shows a page made from an email or an attachment. No scripts, and only what Gate lets through.
WebEngineView {
    id: web
    profile: mailProfile
    backgroundColor: "transparent"
    activeFocusOnPress: false
    settings.javascriptEnabled: false
    settings.localContentCanAccessFileUrls: false
    // Needed for "Show pictures"; the page's policy and Gate decide what loads.
    settings.localContentCanAccessRemoteUrls: true
    settings.pluginsEnabled: false
    settings.localStorageEnabled: false
    settings.dnsPrefetchEnabled: false
    settings.hyperlinkAuditingEnabled: false
    // Links open in the browser; an email never replaces its own page.
    onNavigationRequested: request => {
        const url = request.url.toString()
        if (request.navigationType === WebEngineNavigationRequest.LinkClickedNavigation) {
            request.reject()
            // Only fills in the Calls page. Calling takes a click there.
            if (url.startsWith("tel:")) win.fillNumber(url.slice(4)); else core.openLink(request.url)
        } else if (url !== "about:blank" && !url.startsWith("file://")) {
            request.reject()
        }
    }
    onNewWindowRequested: request => { const url = request.requestedUrl.toString(); if (url.startsWith("tel:")) win.fillNumber(url.slice(4)); else core.openLink(request.requestedUrl) }
    onContextMenuRequested: request => {
        request.accepted = true
        if (request.selectedText) copyMenu.popup()
    }
    Sheet {
        id: copyMenu
        SheetItem { text: qsTr("Call"); icon.name: "call"; shown: phone.bare(web.selectedText) !== ""; onTriggered: win.fillNumber(web.selectedText) }
        SheetItem { text: qsTr("Copy"); icon.name: "content_copy"; onTriggered: web.triggerWebAction(WebEngineView.Copy) }
    }
}
