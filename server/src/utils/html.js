import sanitizeHtml from 'sanitize-html';

// Nội dung công thức (htmlContent) là HTML do người dùng gửi và được app của cả nhóm hiển thị.
// Chỉ giữ các thẻ định dạng; bỏ script, style, iframe, thuộc tính on*, link javascript:...
// để một thành viên không chèn được mã chạy trên máy người khác.
const OPTIONS = {
  allowedTags: [
    'p', 'br', 'hr', 'div', 'span', 'b', 'strong', 'i', 'em', 'u', 's', 'sub', 'sup', 'mark', 'small',
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'ul', 'ol', 'li', 'blockquote', 'pre', 'code',
    'table', 'thead', 'tbody', 'tr', 'th', 'td', 'a', 'img',
  ],
  allowedAttributes: {
    a: ['href', 'title'],
    img: ['src', 'alt', 'title', 'width', 'height'],
    ol: ['start'],
    td: ['colspan', 'rowspan'],
    th: ['colspan', 'rowspan'],
  },
  allowedSchemes: ['http', 'https', 'mailto'],
  allowedSchemesByTag: { img: ['http', 'https'] },
  allowProtocolRelative: false,
  disallowedTagsMode: 'discard',
};

/** HTML an toàn để hiển thị; chuỗi rỗng nếu không còn nội dung. */
export const cleanHtml = (html) => sanitizeHtml(html, OPTIONS).trim();
