// avi.cpp -- the pictures of an .avi file. See avi.hpp.
//
// The file is made of chunks: four letters, the size on 4 bytes, the contents, and a
// byte more when the size is odd. The chunks RIFF and LIST begin with four letters
// more and contain chunks. The file is not to be trusted: every place is checked.

#include "avi.hpp"

#include <QtEndian>

#include <algorithm>
#include <cstring>
#include <functional>
#include <stdexcept>

namespace clautolisp {

namespace {

constexpr int largestSide = 8192;
constexpr qint64 largestImage = 32 * 1024 * 1024;       // pixels
constexpr int mostFrames = 1000000;

quint32 word32(const QByteArray& file, qsizetype at) {
    if (at < 0 || at + 4 > file.size()) throw std::runtime_error("too short");
    return qFromLittleEndian<quint32>(file.constData() + at);
}

quint16 word16(const QByteArray& file, qsizetype at) {
    if (at < 0 || at + 2 > file.size()) throw std::runtime_error("too short");
    return qFromLittleEndian<quint16>(file.constData() + at);
}

bool tagged(const QByteArray& file, qsizetype at, const char* tag) {
    return at + 4 <= file.size() &&
           std::memcmp(file.constData() + at, tag, 4) == 0;
}

// Call DEAL with the place of the tag, that of the contents, and their size, for
// each chunk from START to END. What is cut at the end of the file is left out.
void eachChunk(const QByteArray& file, qsizetype start, qsizetype end,
               const std::function<void(qsizetype, qsizetype, qsizetype)>& deal) {
    while (start + 8 <= end) {
        const qsizetype size = word32(file, start + 4);
        if (size > end - start - 8) return;
        deal(start, start + 8, size);
        start += 8 + size + (size & 1);
    }
}

} // namespace

AviClip::AviClip(const QByteArray& file) : file_(file) {
    if (!tagged(file, 0, "RIFF") || !tagged(file, 8, "AVI ")) {
        throw std::runtime_error("not an .avi file");
    }
    int stream = -1;
    Frame next;
    eachChunk(file, 12, file.size(),
              [&](qsizetype tag, qsizetype start, qsizetype size) {
        if (!tagged(file, tag, "LIST") || size < 4) return;
        if (tagged(file, start, "hdrl")) {
            readHeaders(start + 4, start + size, stream);
        } else if (tagged(file, start, "movi") && stream >= 0) {
            readFrames(start + 4, start + size, stream, next, 0);
        }
    });
    if (stream < 0) throw std::runtime_error("no pictures that can be played");
    if (frames_.isEmpty()) throw std::runtime_error("no pictures");
    restart();
}

void AviClip::readHeaders(qsizetype start, qsizetype end, int& stream) {
    int number = 0;
    eachChunk(file_, start, end,
              [&](qsizetype tag, qsizetype start, qsizetype size) {
        if (tagged(file_, tag, "avih") && size >= 4) {
            const quint32 microseconds = word32(file_, start);
            if (microseconds) {
                period_ = static_cast<int>(
                    std::clamp<quint32>(microseconds / 1000, 10, 60000));
            }
        } else if (tagged(file_, tag, "LIST") && size >= 4 &&
                   tagged(file_, start, "strl")) {
            if (stream < 0) readStream(start + 4, start + size, number, stream);
            ++number;
        }
    });
}

void AviClip::readStream(qsizetype start, qsizetype end, int number,
                         int& stream) {
    bool pictures = false;
    eachChunk(file_, start, end,
              [&](qsizetype tag, qsizetype start, qsizetype size) {
        if (tagged(file_, tag, "strh") && size >= 28) {
            pictures = tagged(file_, start, "vids");
            const double scale = word32(file_, start + 20);
            const double rate = word32(file_, start + 24);
            if (pictures && scale > 0 && rate > 0) {
                period_ = static_cast<int>(
                    std::clamp(1000 * scale / rate, 10.0, 60000.0));
            }
        } else if (tagged(file_, tag, "strf") && pictures && size >= 40) {
            const auto width = static_cast<qint32>(word32(file_, start + 4));
            const auto height = static_cast<qint32>(word32(file_, start + 8));
            const quint32 compression = word32(file_, start + 16);
            bits_ = word16(file_, start + 14);
            runs_ = compression == 1 || tagged(file_, start + 16, "RLE ") ||
                    tagged(file_, start + 16, "mrle");
            if (width < 1 || width > largestSide || height == 0 ||
                height < -largestSide || height > largestSide ||
                static_cast<qint64>(width) * std::abs(height) > largestImage) {
                throw std::runtime_error("pictures of this size");
            }
            if ((compression != 0 && !runs_) || (runs_ && bits_ != 8) ||
                (bits_ != 8 && bits_ != 16 && bits_ != 24 && bits_ != 32)) {
                throw std::runtime_error("pictures of this kind");
            }
            width_ = width;
            height_ = std::abs(height);
            topDown_ = height < 0;
            if (bits_ == 8) {
                const qsizetype table = start + word32(file_, start);
                quint32 used = word32(file_, start + 32);
                if (used == 0 || used > 256) used = 256;
                firstColors_.fill(qRgb(0, 0, 0), 256);
                for (quint32 i = 0; i < used; ++i) {
                    if (table + 4 * i + 4 > start + size) break;
                    firstColors_[i] =
                        0xFF000000 | (word32(file_, table + 4 * i) & 0xFFFFFF);
                }
            }
            stream = number;
        }
    });
}

void AviClip::readFrames(qsizetype start, qsizetype end, int stream,
                         Frame& next, int depth) {
    eachChunk(file_, start, end,
              [&](qsizetype tag, qsizetype start, qsizetype size) {
        if (tagged(file_, tag, "LIST") && size >= 4 && depth == 0 &&
            tagged(file_, start, "rec ")) {
            readFrames(start + 4, start + size, stream, next, depth + 1);
            return;
        }
        // two digits for the stream, then db, dc or pc
        const char* name = file_.constData() + tag;
        if (name[0] < '0' || name[0] > '9' || name[1] < '0' || name[1] > '9' ||
            (name[0] - '0') * 10 + name[1] - '0' != stream) {
            return;
        }
        if (name[2] == 'p' && name[3] == 'c') {
            next.chunks.append({start, size, true});
        } else if (name[2] == 'd' && (name[3] == 'b' || name[3] == 'c')) {
            if (frames_.size() >= mostFrames) return;
            next.chunks.append({start, size, false});
            frames_.append(next);
            next.chunks.clear();
        }
    });
}

void AviClip::restart() {
    current_ = -1;
    colors_ = firstColors_;
    image_ = QImage(width_, height_, bits_ == 8 ? QImage::Format_Indexed8
                                                : QImage::Format_RGB32);
    if (image_.isNull()) throw std::runtime_error("not enough memory");
    if (bits_ == 8) image_.setColorTable(colors_);
    image_.fill(0);
}

QImage AviClip::frame(int index) {
    if (frames_.isEmpty()) return {};
    index = std::clamp(index, 0, count() - 1);
    if (index < current_) restart();
    while (current_ < index) decode(frames_[++current_]);
    return image_;
}

void AviClip::decode(const Frame& frame) {
    for (const Chunk& chunk : frame.chunks) {
        if (chunk.palette) changePalette(chunk);
        else if (chunk.size == 0) continue;     // the same as the one before
        else if (runs_) decodeRuns(chunk);
        else copyRows(chunk);
    }
}

void AviClip::changePalette(const Chunk& chunk) {
    if (bits_ != 8 || chunk.size < 4) return;
    const auto* bytes =
        reinterpret_cast<const uchar*>(file_.constData()) + chunk.start;
    const int first = bytes[0];
    const int count = bytes[1] ? bytes[1] : 256;
    for (int i = 0; i < count && first + i < 256; ++i) {
        const qsizetype at = 4 + 4 * i;
        if (at + 4 > chunk.size) break;
        colors_[first + i] = qRgb(bytes[at], bytes[at + 1], bytes[at + 2]);
    }
    image_.setColorTable(colors_);
}

void AviClip::copyRows(const Chunk& chunk) {
    const qsizetype stride = (static_cast<qsizetype>(width_) * bits_ + 31) / 32 * 4;
    const auto* bytes =
        reinterpret_cast<const uchar*>(file_.constData()) + chunk.start;
    for (int row = 0; row < height_; ++row) {
        if ((row + 1) * stride > chunk.size) return;
        const uchar* from = bytes + row * stride;
        uchar* to = image_.scanLine(topDown_ ? row : height_ - 1 - row);
        if (bits_ == 8) {
            std::memcpy(to, from, width_);
            continue;
        }
        auto* pixels = reinterpret_cast<QRgb*>(to);
        for (int x = 0; x < width_; ++x) {
            if (bits_ == 16) {          // five bits for each colour
                const int value = from[2 * x] | from[2 * x + 1] << 8;
                auto eight = [](int five) { return five << 3 | five >> 2; };
                pixels[x] = qRgb(eight(value >> 10 & 31), eight(value >> 5 & 31),
                                 eight(value & 31));
            } else {
                const uchar* pixel = from + x * (bits_ / 8);
                pixels[x] = qRgb(pixel[2], pixel[1], pixel[0]);
            }
        }
    }
}

// Pairs of bytes: a count and what to repeat; or 0, then 0 for the end of the row,
// 1 for the end, 2 to skip some columns and rows, or the number of the bytes that
// follow, an even number of them in the file.
void AviClip::decodeRuns(const Chunk& chunk) {
    const auto* bytes =
        reinterpret_cast<const uchar*>(file_.constData()) + chunk.start;
    qsizetype at = 0;
    int x = 0, row = 0;
    auto put = [&](int value) {
        if (x < width_ && row < height_) {
            image_.scanLine(height_ - 1 - row)[x] = static_cast<uchar>(value);
        }
        if (x < width_) ++x;
    };
    while (at + 2 <= chunk.size && row < height_) {
        const int count = bytes[at], value = bytes[at + 1];
        at += 2;
        if (count > 0) {
            for (int i = 0; i < count; ++i) put(value);
        } else if (value == 0) {
            x = 0;
            ++row;
        } else if (value == 1) {
            return;
        } else if (value == 2) {
            if (at + 2 > chunk.size) return;
            x = std::min(width_, x + bytes[at]);
            row += bytes[at + 1];
            at += 2;
        } else {
            if (at + value > chunk.size) return;
            for (int i = 0; i < value; ++i) put(bytes[at + i]);
            at += value + (value & 1);
        }
    }
}

} // namespace clautolisp
