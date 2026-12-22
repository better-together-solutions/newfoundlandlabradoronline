import { Controller } from '@hotwired/stimulus'

// Puts a third-party player on the page only when the viewer asks for it.
export default class extends Controller {
  static targets = ['frame', 'player']

  load() {
    this.frameTarget.replaceChildren(this.playerTarget.content.cloneNode(true))
    this.frameTarget.querySelector('iframe').focus()
  }
}
