// avi.hpp -- the pictures of an .avi file, without the sound.
//
// Only what the animation control of Windows plays: pictures that are not
// compressed, or run-length encoded (RLE8).

#pragma once

#include <QByteArray>
#include <QImage>
#include <QVector>

namespace clautolisp {

class AviClip {
public:
    AviClip() = default;
    // Throws std::runtime_error when this cannot be played.
    explicit AviClip(const QByteArray& file);
    int count() const { return static_cast<int>(frames_.size()); }
    QSize size() const { return {width_, height_}; }
    // The time a picture stays, in milliseconds.
    int period() const { return period_; }
    // The picture INDEX. Each one can depend on those before it, so that going
    // forwards is faster.
    QImage frame(int index);
private:
    struct Chunk {
        qsizetype start, size;
        bool palette;                   // a change of the palette
    };
    // The chunks of a picture: the changes of the palette, then itself.
    struct Frame { QVector<Chunk> chunks; };
    QByteArray file_;
    QVector<Frame> frames_;
    QVector<QRgb> colors_, firstColors_;
    QImage image_;
    int current_ = -1, width_ = 0, height_ = 0, bits_ = 0, period_ = 100;
    bool runs_ = false, topDown_ = false;
    void readHeaders(qsizetype start, qsizetype end, int& stream);
    void readStream(qsizetype start, qsizetype end, int number, int& stream);
    void readFrames(qsizetype start, qsizetype end, int stream,
                    Frame& next, int depth);
    void restart();
    void decode(const Frame& frame);
    void changePalette(const Chunk& chunk);
    void copyRows(const Chunk& chunk);
    void decodeRuns(const Chunk& chunk);
};

} // namespace clautolisp
