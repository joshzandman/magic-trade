import Sortable from "sortablejs"

export function createPhotoSortable(list, { onEnd, disabled = false } = {}) {
  return Sortable.create(list, {
    animation: 220,
    easing: "cubic-bezier(0.2, 0, 0, 1)",
    draggable: ".listing-form-photo",
    filter: "a, button",
    preventOnFilter: false,
    forceFallback: true,
    fallbackOnBody: true,
    fallbackTolerance: 4,
    swapThreshold: 0.65,
    delayOnTouchOnly: true,
    delay: 80,
    touchStartThreshold: 5,
    ghostClass: "listing-form-photo-ghost",
    chosenClass: "listing-form-photo-chosen",
    dragClass: "listing-form-photo-drag",
    disabled,
    onEnd
  })
}
