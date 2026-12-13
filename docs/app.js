/* RootCraft GitHub Pages Tutorial Script
 * Copyright (c) 2026 Heh Tec UG (haftungsbeschränkt)
 * License: AGPL-3.0-or-later OR Commercial
 */

(function initRootCraftDocs() {
  "use strict";

  const lightboxModal = document.getElementById("lightboxModal");
  const lightboxImage = document.getElementById("lightboxImage");
  const lightboxCaption = document.getElementById("lightboxCaption");
  const lightboxCloseBtn = document.getElementById("lightboxCloseBtn");

  function openLightbox(imageSrc, captionText) {
    if (!lightboxModal || !lightboxImage || !lightboxCaption) {
      return;
    }
    lightboxImage.src = imageSrc;
    lightboxImage.alt = captionText || "RootCraft Screenshot";
    lightboxCaption.textContent = captionText || "";
    lightboxModal.classList.add("open");
    lightboxModal.setAttribute("aria-hidden", "false");
    document.body.style.overflow = "hidden";
  }

  function closeLightbox() {
    if (!lightboxModal || !lightboxImage) {
      return;
    }
    lightboxModal.classList.remove("open");
    lightboxModal.setAttribute("aria-hidden", "true");
    lightboxImage.src = "";
    document.body.style.overflow = "";
  }

  // Expose globally for inline onclick handlers on thumbnail cards
  window.openLightbox = openLightbox;
  window.closeLightbox = closeLightbox;

  if (lightboxCloseBtn) {
    lightboxCloseBtn.addEventListener("click", closeLightbox);
  }

  if (lightboxModal) {
    lightboxModal.addEventListener("click", function handleBackdropClick(event) {
      if (event.target === lightboxModal) {
        closeLightbox();
      }
    });
  }

  document.addEventListener("keydown", function handleGlobalKeydown(event) {
    if (event.key === "Escape" && lightboxModal && lightboxModal.classList.contains("open")) {
      closeLightbox();
    }
  });
})();
