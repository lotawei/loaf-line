/* 极小的 libvorbis VBR 编码器：build_bgm.py 在 ffmpeg 没编入 libvorbis 时编译并调用它。
 * 用法：ogg_encode <in.f32> <out.ogg> <sample_rate> <channels> <quality 0..1>
 * 输入是交错 float32 小端 PCM；输出是 OGG Vorbis。
 */
#include <stdio.h>
#include <stdlib.h>
#include <vorbis/vorbisenc.h>

static int write_page(FILE *f, ogg_page *og) {
	if (fwrite(og->header, 1, (size_t)og->header_len, f) != (size_t)og->header_len) {
		return 1;
	}
	if (fwrite(og->body, 1, (size_t)og->body_len, f) != (size_t)og->body_len) {
		return 1;
	}
	return 0;
}

int main(int argc, char **argv) {
	if (argc < 6) {
		fprintf(stderr, "usage: %s in.f32 out.ogg rate channels quality\n", argv[0]);
		return 2;
	}
	const char *in_path = argv[1];
	const char *out_path = argv[2];
	const long rate = atol(argv[3]);
	const int channels = atoi(argv[4]);
	const float quality = (float)atof(argv[5]);
	if (channels != 2 || rate <= 0) {
		fprintf(stderr, "ogg_encode: expect stereo 48k input\n");
		return 2;
	}
	FILE *fin = fopen(in_path, "rb");
	if (fin == NULL) {
		perror("ogg_encode: open in");
		return 1;
	}
	FILE *fout = fopen(out_path, "wb");
	if (fout == NULL) {
		perror("ogg_encode: open out");
		fclose(fin);
		return 1;
	}

	vorbis_info vi;
	vorbis_info_init(&vi);
	if (vorbis_encode_init_vbr(&vi, channels, rate, quality) != 0) {
		fprintf(stderr, "ogg_encode: vorbis_encode_init_vbr failed\n");
		return 1;
	}
	vorbis_comment vc;
	vorbis_comment_init(&vc);
	vorbis_comment_add_tag(&vc, "ENCODER", "loaf-line build_bgm.py / libvorbis");

	vorbis_dsp_state vd;
	vorbis_analysis_init(&vd, &vi);
	vorbis_block vb;
	vorbis_block_init(&vd, &vb);
	ogg_stream_state os;
	ogg_stream_init(&os, 20261216);

	ogg_packet header;
	ogg_packet header_comm;
	ogg_packet header_code;
	vorbis_analysis_headerout(&vd, &vc, &header, &header_comm, &header_code);
	ogg_stream_packetin(&os, &header);
	ogg_stream_packetin(&os, &header_comm);
	ogg_stream_packetin(&os, &header_code);
	ogg_page og;
	while (ogg_stream_flush(&os, &og)) {
		if (write_page(fout, &og)) {
			fprintf(stderr, "ogg_encode: write header failed\n");
			return 1;
		}
	}

	const int chunk = 1024;
	float *buf = (float *)malloc(sizeof(float) * (size_t)chunk * (size_t)channels);
	if (buf == NULL) {
		fprintf(stderr, "ogg_encode: out of memory\n");
		return 1;
	}
	for (;;) {
		size_t got = fread(buf, sizeof(float), (size_t)chunk * (size_t)channels, fin);
		int frames = (int)(got / (size_t)channels);
		if (frames == 0) {
			vorbis_analysis_wrote(&vd, 0);
		} else {
			float **buffer = vorbis_analysis_buffer(&vd, frames);
			for (int ch = 0; ch < channels; ch++) {
				for (int i = 0; i < frames; i++) {
					buffer[ch][i] = buf[i * channels + ch];
				}
			}
			vorbis_analysis_wrote(&vd, frames);
		}
		while (vorbis_analysis_blockout(&vd, &vb) == 1) {
			vorbis_analysis(&vb, NULL);
			vorbis_bitrate_addblock(&vb);
			ogg_packet op;
			while (vorbis_bitrate_flushpacket(&vd, &op)) {
				ogg_stream_packetin(&os, &op);
				while (ogg_stream_pageout(&os, &og)) {
					if (write_page(fout, &og)) {
						fprintf(stderr, "ogg_encode: write page failed\n");
						return 1;
					}
				}
			}
		}
		if (frames == 0) {
			break;
		}
	}
	while (ogg_stream_flush(&os, &og)) {
		if (write_page(fout, &og)) {
			fprintf(stderr, "ogg_encode: flush page failed\n");
			return 1;
		}
	}
	free(buf);
	fclose(fin);
	fclose(fout);
	ogg_stream_clear(&os);
	vorbis_block_clear(&vb);
	vorbis_dsp_clear(&vd);
	vorbis_comment_clear(&vc);
	vorbis_info_clear(&vi);
	return 0;
}
